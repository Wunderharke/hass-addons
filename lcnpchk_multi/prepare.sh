#!/bin/bash
# Build the filesystem in /out without loading package indexes on the host Pi.
set -euo pipefail

download() {
    curl -fsSL --proto '=https' --connect-timeout 15 --max-time 120 --retry 2 -o "$1" "$2"
}

verify() {
    printf '%s  %s\n' "$1" "$2" | sha256sum --check -
}

# Issendorff LCN-PCHK 3.2.2
case "${1:?Missing target architecture}" in
    amd64)
        id=8086
        digest=a6ff392eb3784585a74cbd09021b62078686ec75d32107eb9b24aad58a65a995
        ;;
    arm64)
        id=8088
        digest=4a2b4a4245218295f2b28adc11aad42d5e3bf196502ddafa7fcd8a3e95f8991d
        ;;
    *)
        echo "Unsupported target architecture: $1" >&2
        exit 1
        ;;
esac

packages="$PWD/armhf.sha256"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cd "$scratch"

download pchk.zip "https://www.lcn.eu/?wpdmdl=$id"
verify "$digest" pchk.zip
mkdir /out /out/lcnpchk /out/lcnpchk/log
# Both pinned ZIPs contain one deflated tar file, supported by GNU gzip.
gzip -dc pchk.zip | tar -xf - --no-same-owner -C /out/lcnpchk lcnpchk Data
chmod 755 /out/lcnpchk/lcnpchk

if [[ $1 == amd64 ]]; then
    exit 0
fi

# Use signed Debian trixie and trixie-security package metadata to refresh
# armhf.sha256. The snapshot keeps the same files available after mirror rotation.
while read -r sha path; do
    echo "Fetching ${path##*/}"
    if ! download runtime.deb "https://deb.debian.org/$path"; then
        download runtime.deb "https://snapshot.debian.org/archive/${path%%/*}/20261226T000000Z/${path#*/}"
    fi
    verify "$sha" runtime.deb
    dpkg-deb -x runtime.deb runtime
done < "$packages"

# The Pi executable uses the armhf loader alongside the native 64-bit S6.
libs=runtime/usr/lib/arm-linux-gnueabihf
dest=/out/usr/lib/arm-linux-gnueabihf
install -D "$libs/ld-linux-armhf.so.3" /out/usr/lib/ld-linux-armhf.so.3
install -Dt "$dest" "$libs"/{libc.so.6,libm.so.6,libpthread.so.0,librt.so.1,libgcc_s.so.1,libstdc++.so.6,libcrypt.so.1}

download wiringpi.deb https://github.com/WiringPi/WiringPi/releases/download/3.2/wiringpi_3.2_armhf.deb
verify 22429dec16ee7f76399cbe73b0a8ab37c06ce4db54f818944c3f2d75c93b04ae wiringpi.deb
dpkg-deb -x wiringpi.deb wiringpi
install wiringpi/usr/lib/libwiringPi.so.3.2 "$dest/libwiringPi.so"
