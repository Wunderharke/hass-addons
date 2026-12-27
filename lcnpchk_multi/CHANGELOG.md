# Changelog

## 1.0.11

- Remove `num_host_connections`. PCHK 3.2.2 reports `numHostConnections`
  in its statistics and ignores the XML setting used in earlier releases.
  Remove the old option if it remains in your saved YAML.
- Add **Product key first** for original LCN-PCHKL extension codes. Put the
  base key first and enable the switch to identify each extension explicitly.
  Automatic detection remains the default for existing key lists.
- Reduce installation memory use by skipping APT package indexes and
  downloading only the required ARM packages with SHA-256 verification.
  The native Raspberry Pi executable is unchanged.

## 1.0.10

### Upgrade steps

- Reselect the serial device if it was saved as a bare name. The add-on now
  requests only the selected serial port and the Pi GPIO devices used by WiringPi.
- Set a unique PCHK password and update clients using the old default login.
  Supply the registered license holder and at least one key.
- Review existing port mappings. New installations leave the remote
  configuration port 4220 unpublished.
- Use 64-bit Home Assistant OS on ARM. Support for 32-bit hosts has ended.

### Fixes

- Generate valid, private XML once per container start. Service restarts
  preserve one connection count, which defaults to 1.
- Reject invalid settings before launching PCHK and propagate fatal exits to
  Supervisor.
- Verify downloads over HTTPS and check their SHA-256 digests. Restore the
  native Raspberry Pi executable with matching 32-bit libraries and WiringPi
  in the 64-bit Pi image. Keep the native Debian executable on amd64.
- Remove raw memory, raw USB and broad serial access. Add English and German
  settings descriptions.
