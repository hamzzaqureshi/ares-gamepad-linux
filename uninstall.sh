#!/usr/bin/env bash
# Remove Cosmic Byte Ares Pro driver, rules, service, and CLI tool.
set -euo pipefail

KVER="$(uname -r)"

if [ "$EUID" -ne 0 ]; then
    exec sudo "$0" "$@"
fi

echo "[1/4] Removing boot service..."
if command -v systemctl >/dev/null 2>&1; then
    systemctl stop usbcore-quirks.service 2>/dev/null || true
    systemctl disable usbcore-quirks.service 2>/dev/null || true
fi
rm -f /etc/systemd/system/usbcore-quirks.service
if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
fi

echo "[2/4] Removing udev rules..."
rm -f /etc/udev/rules.d/70-cosmicbyte-ares.rules /etc/udev/rules.d/70-ares-gamesir.rules
if command -v udevadm >/dev/null 2>&1; then
    udevadm control --reload-rules
    udevadm trigger
fi

echo "[3/4] Removing xpad driver override..."
rm -f "/lib/modules/$KVER/updates/xpad.ko"*
depmod -a "$KVER"
rmmod xpad 2>/dev/null || true
modprobe xpad 2>/dev/null || true

echo "[4/4] Removing CLI tool and hooks..."
rm -f /usr/local/bin/ares-ctl
rm -f /etc/pacman.d/hooks/95-ares-gamepad-xpad.hook
rm -rf /usr/src/ares-gamepad-linux /usr/src/ares-gamepad-linux-*

echo "Uninstall complete. System restored to default settings."
