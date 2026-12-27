# Home Assistant add-ons

[LCN-PCHK (Multi-Connection)](lcnpchk_multi/README.md) connects the
[Home Assistant LCN integration](https://www.home-assistant.io/integrations/lcn/)
to an LCN bus through a USB or serial coupler. With enough licensed connections,
Home Assistant and another PCHK client can use the same coupler simultaneously.

## Install

[Add this repository to Home Assistant](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2FWunderharke%2Fhass-addons)

To add it manually, go to **Settings → Apps → Install app**, open the top-right
menu, select **Repositories**, paste the URL below and select **Add**.

```text
https://github.com/Wunderharke/hass-addons
```

Install **LCN-PCHK (Multi-Connection)**, then follow the
[configuration and upgrade guide](lcnpchk_multi/DOCS.md).

## Development

On an amd64 or ARM64 host, run the following from the repository root.
The build downloads the vendor package. The tests use temporary settings, no
physical devices and no external network.

```sh
docker build -t lcnpchk:test lcnpchk_multi
python3 tests/smoke.py lcnpchk:test
```

For Podman, use `podman build --format=docker` with the same arguments and
set `CONTAINER_ENGINE=podman` for the Python command. The
[CI workflow](.github/workflows/test.yml) checks the manifest, runs ShellCheck,
builds both architectures and exercises failure handling and restarts.
It checks the real PCHK listeners on amd64. On a Pi, run
`tests/check-armhf lcnpchk:test` to check the packaged ARM files and
resolve the shared libraries with the native loader. The static checks also
work on a cross-built ARM64 image on an x86 host with `readelf`.

To test the Pi build with limited memory on an amd64 or ARM64 host, use
Podman with cgroup memory limits enabled. The limit applies to build steps
and excludes the container engine and other services.

```sh
podman build --format=docker --no-cache --platform=linux/arm64 \
  --memory=96m --memory-swap=96m -t lcnpchk:test-pi lcnpchk_multi
CONTAINER_ENGINE=podman tests/check-armhf lcnpchk:test-pi
```

The Pi build avoids downloading APT indexes on the Home Assistant host.
Before each release, check the four packages in
[`armhf.sha256`](lcnpchk_multi/armhf.sha256) for updates using the signed
Debian trixie and trixie-security armhf indexes. When updating a package,
refresh its SHA-256 and path together and select a Debian snapshot in
[`prepare.sh`](lcnpchk_multi/prepare.sh) that includes all four versions.
