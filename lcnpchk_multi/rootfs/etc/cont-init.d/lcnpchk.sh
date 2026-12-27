#!/bin/bash
# Render one PCHK configuration per container start from Supervisor's options.
set -euo pipefail
umask 077

# Keep secrets out of command arguments and diagnostics. Validate the entire
# input before replacing a previous configuration, including on manual runs.
options=$(jq -es '
    def text: type == "string" and test("\\S") and
        (test("[\u0000-\u001f\ufffe\uffff]") | not);
    def integer: type == "number" and floor == .;
    def require($key; check):
        if .[$key] | check then . else error("Invalid or missing option: " + $key) end;

    if length != 1 or (.[0] | type) != "object" then error("Expected one options object")
    else {host_id: 4, timeout: 1800, product_key_first: false, sync_time: "auto"} + .[0] end
    | require("device"; text)
    | require("user"; text and (contains(":") | not))
    | require("password"; text)
    | if .user == "lcn" and .password == "lcn" then error("Change the default PCHK password") else . end
    | require("licensee"; text)
    | require("license_keys"; type == "array" and length > 0 and all(.[]; text))
    | require("product_key_first"; type == "boolean")
    | require("host_id"; integer and . >= 1 and . <= 255)
    | require("timeout"; integer and . >= 0)
    | require("sync_time"; text)
' /data/options.json)

option() {
    jq -r "$1" <<< "$options"
}

# PCHK expects a tty name. The Supervisor device picker can supply a stable
# /dev/serial symlink, while older configurations use a bare name.
device=$(option '.device')
case "$device" in
    /dev/serial/by-id/*|/dev/serial/by-path/*)
        device=$(readlink -e -- "$device") || {
            echo "Cannot resolve the selected serial device" >&2
            exit 1
        }
        ;;
esac
device=${device#/dev/}
if [[ ! $device =~ ^tty[A-Za-z0-9._-]*$ ]]; then
    echo "Select a serial tty device" >&2
    exit 1
fi

sync_time=$(option '.sync_time')
sync_url=""
case "$sync_time" in
    auto) sync_type="SyncAutoDetect" ;;
    disabled) sync_type="SyncDisabled" ;;
    system) sync_type="SyncSystemTime" ;;
    pool.ntp.org|time.nist.gov|time-nw.nist.gov|time-a.nist.gov|time-b.nist.gov|ptbtime1.ptb.de|ptbtime2.ptb.de)
        sync_type="SyncNtpTime"
        sync_url=$sync_time
        ;;
    *)
        echo "Invalid sync_time option" >&2
        exit 1
        ;;
esac

# PCHK 3.2.2 requires the MD5 digest of the exact password bytes, without LF.
password_hash=$(jq -j '.password' <<< "$options" | md5sum)
user=$(option '.user | @html')
licensee=$(option '.licensee | @html')
# Original codes use the vendor's Auto* input types. PCHK converts recognized
# keys when it saves the file. numHostConnections is an XML-RPC statistic.
license_keys=$(jq -r '
    .product_key_first as $ordered
    | .license_keys | to_entries[]
    | (if $ordered == false then "AutoKey"
       elif .key == 0 then "AutoProductKey"
       else "AutoUpgradeKey" end) as $type
    | @html "      <LicenseKey xsi:type=\"\($type)\">\(.value)</LicenseKey>"
' <<< "$options")
host_id=$(option '.host_id')
timeout=$(option '.timeout')

tmp=$(mktemp /data/.lcnpchk.xml.XXXXXX)
trap 'rm -f -- "$tmp"' EXIT
cat > "$tmp" <<XML
<?xml version="1.0" encoding="UTF-8" ?>
<LcnPchkConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="lcnpchkconfig.xsd">
  <Header>
    <Version major="1" minor="0" />
    <Generator>LCN-PCHK 3.2</Generator>
  </Header>
  <Global>
    <Language>de</Language>
  </Global>
  <LicenseInformation>
    <Licensee>$licensee</Licensee>
    <LicenseKeys>
$license_keys
    </LicenseKeys>
  </LicenseInformation>
  <LcnRealTimeClockSync xsi:type="$sync_type" rtcForce="false">$sync_url</LcnRealTimeClockSync>
  <Communication>
    <LCNPort throttling="true" useCTS="true" checkDSR="true" checkCDDelay="8" resetRTSDelay="1">$device</LCNPort>
    <HostPort>TCP/IP</HostPort>
    <TCPPortNum>4114</TCPPortNum>
    <TCPInactivityTimeout>$timeout</TCPInactivityTimeout>
    <User>$user:${password_hash%% *}</User>
    <HostId>$host_id</HostId>
    <RemoteConfigurationXmlRpcPort>4220</RemoteConfigurationXmlRpcPort>
  </Communication>
</LcnPchkConfiguration>
XML
mv -fT -- "$tmp" /data/lcnpchk.xml
trap - EXIT
