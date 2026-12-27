# Set up LCN-PCHK (Multi-Connection)

You need an LCN-PKU USB coupler or LCN-PK serial coupler, the registered
license holder name and valid LCN-PCHK keys. The
[Home Assistant LCN integration](https://www.home-assistant.io/integrations/lcn/)
uses one connection. Allow one more for each simultaneous PCHK client, up to
the [connections licensed for PCHK 3.x](https://www.lcn.eu/lcn-fuer-installateure/produkte/download/lcn-pchk/).

## Upgrading to 1.0.11

Remove `num_host_connections` if it remains in your YAML. In PCHK 3.2.2,
`numHostConnections` is an XML-RPC statistic. PCHK can drop this field when
it saves its own XML. The [base license](https://www.lcn.eu/lcn-fuer-installateure/produkte/download/lcn-pchk/)
allows one TCP client. Each recognized [LCN-PCHKL extension](https://webshop.lcn.eu/LCN-PCHKL/30128)
adds one more.

## Upgrading from 1.0.9 or earlier

1. Open the add-on's **Configuration** tab. Select the coupler again if your
   old device setting was a bare name such as `ttyUSB0`. Supervisor needs
   a full path such as `/dev/ttyUSB0` to grant access to that device.
2. Replace the old `lcn` / `lcn` login with a unique password. Update each
   client, including Home Assistant. Verify your license holder and keys.
3. Review **Network**. Clear any saved host mapping for port 4220 unless you
   use remote configuration. Save the settings and restart the add-on.

## Platforms and installation

- Use Home Assistant OS on `amd64` or a compatible 64-bit Raspberry Pi. On a Raspberry Pi 3 Model B
  or B+, use the [64-bit Home Assistant OS image](https://contributors.home-assistant.io/os/operating-system/raspberry-pi/)
  (`rpi3_64`). The 32-bit `armv7` and `armhf` platforms are unsupported.
- The Raspberry Pi image includes the original 32-bit ARM PCHK executable,
  the armhf loader and libraries, and [WiringPi 3.2](https://github.com/WiringPi/WiringPi/releases/tag/3.2).
  The processor and kernel must support native 32-bit ARM programs. The
  64-bit container starts PCHK directly without an emulator.
- WiringPi initializes GPIO even with a USB coupler. The add-on requests
  the available Pi GPIO memory device (`/dev/gpiomem` on a Pi 3 or 4,
  `/dev/gpiomem0` on a Pi 5). It does not request `/dev/mem` or `SYS_RAWIO`.
- [Add the repository](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2FWunderharke%2Fhass-addons)
  or add `https://github.com/Wunderharke/hass-addons` under **Settings → Apps →
  Install app → ⋮ → Repositories**. Install **LCN-PCHK (Multi-Connection)**.
  Supervisor builds the image on the host. It needs internet access to
  download PCHK and, on Raspberry Pi, the required libraries.

### If installation fails

Open **Settings → System → Logs**. Select **Supervisor** and search for
`lcnpchk_multi` to find the build error. If Home Assistant became unavailable,
select **Host** and check the same time for `oom-kill` or `Out of memory`.
The kernel log can identify which process was killed.

If the interface is down, use the Pi's local console. At the `ha >` prompt,
run `supervisor logs -n 300` and `host logs -n 500`. In a terminal with
the Home Assistant CLI, prefix each command with `ha`. Remove passwords,
license keys and tokens before sharing logs.

## Configure and connect

1. Connect the coupler and open **Configuration**. Select the serial device,
   preferably a stable `/dev/serial/by-id/…` entry. Leave protection mode on.
2. Enter the login, license holder and keys. Save, start the add-on and
   check its **Log** tab.
3. Open **Settings → Devices & services → Add integration → LCN**. Enter the
   Home Assistant host's LAN address, the published PCHK port (default 4114)
   and the PCHK login.
4. For two clients, enter the original product code followed by the
   LCN-PCHKL extension code. Enable **Product key first**, save and restart
   the add-on. Keep Home Assistant connected while testing the other client.

### Example for two clients

Replace the device, credentials and license placeholders with your own values.
Enter each original code without spaces or dashes. Quote strings in YAML
to preserve punctuation. Enter a literal `&` as printed. The add-on escapes
it for XML.

```yaml
device: /dev/ttyUSB0
user: lcn
password: "replace with a unique password"
licensee: "registered name"
license_keys:
  - "PRODUCTKEY"
  - "UPGRADEKEY"
product_key_first: true
```

| Option | Default | Meaning |
| --- | --- | --- |
| `device` | Required | Serial device selected in Home Assistant |
| `user` | `lcn` | PCHK login name without a colon |
| `password` | Required | Unique password shared by the PCHK clients |
| `licensee` | Required | Exact name on the license |
| `license_keys` | Required | One or more product or upgrade keys, one per entry |
| `product_key_first` | `false` | With this enabled, the first code is the product key and all remaining codes are LCN-PCHKL extensions. Otherwise PCHK detects each key type. |
| `host_id` | `4` | PCHK address on the bus, from 1 to 255 |
| `timeout` | `1800` | Idle timeout in seconds, zero or greater |
| `sync_time` | `auto` | Automatic detection, `system`, `disabled` or a listed NTP server |

The available time servers are `pool.ntp.org`, `time.nist.gov`,
`time-nw.nist.gov`, `time-a.nist.gov`, `time-b.nist.gov`, `ptbtime1.ptb.de`
and `ptbtime2.ptb.de`.

### If a second client hits the connection limit

Check the license and active connections in PCHK Monitor. If automatic
detection missed an extension, use the order shown above. **Product key
first** selects the [vendor's XML input types](https://forum.lcn.eu/attachment.php?aid=1122#page=2)
`AutoProductKey` and `AutoUpgradeKey`. PCHK validates the codes itself.

From a shell inside the running add-on, this command prints only the key
types and counts. Keep the full XML private.

```sh
grep -oE 'xsi:type="(AutoKey|AutoProductKey|AutoUpgradeKey|ProductKey|UpgradeKey)"' /data/lcnpchk.xml | sort | uniq -c
```

After PCHK saves its configuration, look for a `ProductKey` and one
`UpgradeKey` per recognized extension. If entries still show `Auto…`, check
the exact registered license holder, each original code and the license
status in PCHK Monitor. Ask Issendorff to verify the extensions if needed.

## Network and troubleshooting

- **4114/TCP** is published on the host for Home Assistant and other PCHK
  clients. Restrict access to trusted devices.
- **4220/TCP** is for remote configuration via PCHK Monitor. The daemon
  listens inside the container. Host publication is off by default. Keep
  both ports off the public internet.
- The add-on regenerates its XML from the saved options on each container
  start. Save lasting changes in Home Assistant. Edits made through PCHK
  Monitor will be overwritten.
- If startup fails, check **Log** for the option name or process exit code.
  Confirm the selected coupler is connected and no other service has opened
  the serial port. If only a second client fails, check the installed
  licenses and active client count.
- On a Pi, an **Exec format error** can indicate missing 32-bit ARM kernel
  support. A **wiringPiSetup** error points to board detection or GPIO
  access. Check that the host provides the appropriate GPIO memory device.
