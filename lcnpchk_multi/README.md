# LCN-PCHK (Multi-Connection)

Connect an LCN-PKU or LCN-PK to the
[Home Assistant LCN integration](https://www.home-assistant.io/integrations/lcn/).
LCN-PCHK 3.2.2 allows one TCP client with the base license and one more
per recognized LCN-PCHKL extension. If automatic detection misses an
extension, put the base code first and enable **Product key first**.

The add-on downloads [Issendorff's LCN-PCHK 3.2.2](https://www.lcn.eu/service/software/)
during installation and checks the archive's SHA-256 digest. The repository
does not include the vendor software or license keys.

| Home Assistant architecture | PCHK runtime |
| --- | --- |
| `amd64` | Native Debian executable |
| `aarch64` on Raspberry Pi | Native 32-bit Raspberry Pi executable with armhf libraries |

On a Raspberry Pi 3 Model B, use 64-bit Home Assistant OS. The Pi runs the
vendor's 32-bit program directly using the kernel's compatibility support.
WiringPi needs access to the Pi's GPIO device even for a USB coupler.

**Upgrading from 1.0.9 or earlier?** Reselect your serial device, replace the
old default password and check your port mappings. See the
[setup guide](DOCS.md) and [release notes](CHANGELOG.md).
