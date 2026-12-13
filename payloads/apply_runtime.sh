#!/bin/sh
set -e

base=/var/root/i7br
backup="$base/backup/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$backup"
chmod 755 "$base/mount_bindfs" "$base/mobileactivationd.patched"
ldid -S"$base/mount_bindfs.entitlements.plist" "$base/mount_bindfs"

for f in /private/var/containers/Data/System/*/Library/internal/data_ark.plist; do
    uuid_path=${f#/private/var/containers/Data/System/}
    uuid=${uuid_path%%/*}
    cp "$f" "$backup/$uuid.data_ark.plist"
done

restore_activation() {
    launchctl bootout system/com.apple.mobileactivationd 2>/dev/null || true
    if mount | grep -q ' on /usr/libexec '; then
        umount /usr/libexec
    fi
    launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.mobileactivationd.plist
}

if ! mount | grep -q ' on /usr/libexec '; then
    rm -rf "$base/libexec-overlay"
    mkdir -p "$base/libexec-overlay"
    ldid -e /usr/libexec/mobileactivationd > "$base/mobileactivationd.entitlements"
    cp -a /usr/libexec/. "$base/libexec-overlay/"
    cp "$base/mobileactivationd.patched" "$base/libexec-overlay/mobileactivationd"
    chmod 755 "$base/libexec-overlay/mobileactivationd"
    ldid -S"$base/mobileactivationd.entitlements" "$base/libexec-overlay/mobileactivationd"
    "$base/mount_bindfs" "$base/libexec-overlay" /usr/libexec
fi

launchctl bootout system/com.apple.mobileactivationd 2>/dev/null || true
if ! launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.mobileactivationd.plist; then
    restore_activation
    exit 1
fi
launchctl kickstart system/com.apple.mobileactivationd
sleep 2
if ! launchctl print system/com.apple.mobileactivationd | grep -q 'state = running'; then
    restore_activation
    exit 1
fi

buddy=/private/var/mobile/Library/Preferences/com.apple.purplebuddy.plist
if [ -f "$buddy" ]; then
    cp "$buddy" "$backup/com.apple.purplebuddy.plist"
    chflags nouchg "$buddy" 2>/dev/null || true
else
    touch "$backup/com.apple.purplebuddy.absent"
fi
dd if="$base/com.apple.purplebuddy.plist" of="$buddy"
chown mobile:mobile "$buddy"
chmod 600 "$buddy"
killall cfprefsd 2>/dev/null || true
killall Setup 2>/dev/null || true
launchctl kickstart -k system/com.apple.SpringBoard
sleep 4

if ! launchctl print system/com.apple.SpringBoard | grep -q 'state = running'; then
    restore_activation
    launchctl kickstart -k system/com.apple.SpringBoard
    exit 1
fi

printf '\nActivation service:\n'
launchctl print system/com.apple.mobileactivationd | head -18
printf '\nSpringBoard:\n'
launchctl print system/com.apple.SpringBoard | head -18
printf '\nActivation records:\n'
factory_activated=0
for f in /private/var/containers/Data/System/*/Library/internal/data_ark.plist; do
    state=$(plutil -show "$f" 2>&1 || true)
    printf '%s\n' "$state"
    case "$state" in
        *FactoryActivated*) factory_activated=1 ;;
    esac
done
if [ "$factory_activated" -ne 1 ]; then
    printf '未找到 FactoryActivated 状态。\n' >&2
    exit 1
fi
printf '\nSetup processes (no output is expected):\n'
if ps aux | grep '/Applications/Setup.app/Setup' | grep -v grep; then
    printf 'Setup 仍在运行，请检查激活循环。\n' >&2
    exit 1
fi
printf '\nRuntime bypass active. Backup: %s\n' "$backup"
