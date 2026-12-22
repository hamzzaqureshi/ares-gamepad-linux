#!/usr/bin/env bash
# Plug-and-play Linux installer for Cosmic Byte Ares Pro (wired & 2.4GHz dongle).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUNNING_KVER="$(uname -r)"
KVER="${1:-${KVERSION:-$RUNNING_KVER}}"
MOD_DIR="/lib/modules/$KVER/updates"
QUIRK_LIST=(
    "045e:02fd:r" "3537:0575:r" "3537:100b:r" "3537:1052:r"
    "3537:1053:r" "20bc:5001:r" "2563:0575:r" "2563:028e:r" "2c16:a2b3:r"
)

if [ "$EUID" -ne 0 ]; then
    exec sudo "$0" "$@"
fi

if [ ! -d "/lib/modules/$KVER/build" ]; then
    echo "Error: kernel headers not found at /lib/modules/$KVER/build" >&2
    exit 1
fi

apply_quirks() {
    local f="/sys/module/usbcore/parameters/quirks"
    [ -w "$f" ] || return 0
    local cur out q
    cur="$(cat "$f" 2>/dev/null || true)"
    out="$cur"
    for q in "${QUIRK_LIST[@]}"; do
        case ",$out," in
            *,"$q",*) ;;
            *) out="${out:+$out,}$q" ;;
        esac
    done
    printf '%s' "$out" > "$f"
}

echo "[1/5] Applying USB descriptor quirk ('r')..."
apply_quirks

echo "[2/5] Installing boot service and udev rules..."
install -Dm644 "$DIR/config/usbcore-quirks.service" /etc/systemd/system/usbcore-quirks.service
install -Dm644 "$DIR/config/70-cosmicbyte-ares.rules" /etc/udev/rules.d/70-cosmicbyte-ares.rules

if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
    systemctl enable usbcore-quirks.service >/dev/null 2>&1 || true
fi

if command -v udevadm >/dev/null 2>&1; then
    udevadm control --reload-rules
    udevadm trigger
fi

echo "[3/5] Building xpad driver for kernel $KVER..."
make -C "$DIR/driver" KVERSION="$KVER" clean >/dev/null 2>&1 || true
make -C "$DIR/driver" KVERSION="$KVER" >/dev/null

echo "[4/5] Installing kernel module..."
mkdir -p "$MOD_DIR"
rm -f "$MOD_DIR/xpad.ko" "$MOD_DIR/xpad.ko.zst" "$MOD_DIR/xpad.ko.xz"

if command -v zstd >/dev/null 2>&1 && ls "/lib/modules/$KVER"/kernel/drivers/input/joystick/xpad.ko.zst >/dev/null 2>&1; then
    zstd -f -q -19 "$DIR/driver/xpad.ko" -o "$MOD_DIR/xpad.ko.zst"
elif command -v xz >/dev/null 2>&1 && ls "/lib/modules/$KVER"/kernel/drivers/input/joystick/xpad.ko.xz >/dev/null 2>&1; then
    xz -c "$DIR/driver/xpad.ko" > "$MOD_DIR/xpad.ko.xz"
else
    install -Dm644 "$DIR/driver/xpad.ko" "$MOD_DIR/xpad.ko"
fi

depmod -a "$KVER"
if [ "$KVER" = "$RUNNING_KVER" ]; then
    rmmod xpad 2>/dev/null || true
    modprobe xpad
fi

echo "[5/5] Installing ares-ctl CLI..."
install -Dm755 "$DIR/bin/ares-ctl" /usr/local/bin/ares-ctl

# Keep driver working across kernel upgrades on Arch/CachyOS.
if [ -d /etc/pacman.d/hooks ]; then
    if [ "$DIR" != "/usr/src/ares-gamepad-linux" ]; then
        rm -rf /usr/src/ares-gamepad-linux
        mkdir -p /usr/src/ares-gamepad-linux
        cp -a "$DIR/bin" "$DIR/config" "$DIR/driver" "$DIR/install.sh" "$DIR/uninstall.sh" /usr/src/ares-gamepad-linux/
    fi
    cat > /etc/pacman.d/hooks/95-ares-gamepad-xpad.hook << 'EOF'
[Trigger]
Type = Path
Operation = Install
Operation = Upgrade
Target = usr/lib/modules/*/vmlinuz

[Action]
Description = Rebuilding ares-gamepad-linux driver for updated kernels...
When = PostTransaction
Exec = /bin/sh -c 'for d in /usr/lib/modules/*/build; do k=$(basename "$(dirname "$d")"); /usr/bin/bash /usr/src/ares-gamepad-linux/install.sh "$k"; done'
EOF
fi

echo ""
echo "Done. Unplug and replug the controller or 2.4GHz dongle."
echo "The center LED should turn solid yellow. Run 'ares-ctl status' to check."
