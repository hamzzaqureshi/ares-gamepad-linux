# Cosmic Byte Ares Pro — Linux Driver

[![License: GPL v2](https://img.shields.io/badge/License-GPL%20v2-blue.svg)](LICENSE)

> Plug-and-play XInput mode (yellow LED) and dual-motor rumble fix for the Cosmic Byte Ares Pro on Linux.

## Fastest Install

Requires Linux 6.6+, kernel headers, and `make`.

```bash
git clone https://github.com/hamzzaqureshi/ares-gamepad-linux.git
cd ares-gamepad-linux
sudo ./install.sh
```

Unplug and replug the controller or 2.4GHz dongle. The center LED turns solid yellow.

## Verify and Test

```bash
ares-ctl status        # Check USB quirk, LED mode, and driver
ares-ctl test          # Test left, right, and dual rumble (needs python-evdev)
sudo ares-ctl fix      # Re-apply USB quirk without reboot
```

## Packaging

Versioned `.tar.gz`, `.tar.bz2`, and `.zip` source archives (with `SHA256SUMS`) live on [GitHub Releases](https://github.com/hamzzaqureshi/ares-gamepad-linux/releases). The [Makefile](Makefile) supports `DESTDIR`, `PREFIX`, and `KVERSION`.

## Why This Fix Works

The controller expects a 255-byte USB descriptor request. Linux sends 9 bytes by default, which causes error `-71` and drops the gamepad into green Android mode (no rumble).

Enabling `usbcore` quirk `'r'` makes Linux request 255 bytes directly and keeps the gamepad in yellow XInput mode.

```mermaid
flowchart LR
    subgraph Before["Without fix (default)"]
        A1["Linux: request 9 bytes"] --> B1["Ares Pro: error -71"] --> C1["Green HID (no rumble)"]
    end
    subgraph After["With fix (quirk 'r')"]
        A2["Linux: request 255 bytes"] --> B2["Ares Pro: full response"] --> C2["Yellow XInput (rumble works)"]
    end
```

## Uninstall

```bash
sudo ./uninstall.sh
```

## License

GNU General Public License v2.0 ([LICENSE](LICENSE)).
