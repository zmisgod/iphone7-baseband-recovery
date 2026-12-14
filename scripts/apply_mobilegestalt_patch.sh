#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
source "$ROOT/scripts/device_ssh.sh"

REBOOT=0
if [[ $# -gt 1 ]]; then
    printf '用法：%s [--reboot]\n' "$0" >&2
    exit 2
elif [[ ${1:-} == '--reboot' ]]; then
    REBOOT=1
elif [[ $# -eq 1 ]]; then
    printf '未知参数：%s\n' "$1" >&2
    exit 2
fi

if ! command -v python3 >/dev/null 2>&1; then
    printf '缺少 python3。\n' >&2
    exit 1
fi

start_device_tunnel
trap stop_device_tunnel EXIT

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
BACKUP_DIR="$I7BR_WORKDIR/backups"
mkdir -p "$BACKUP_DIR" "$I7BR_WORKDIR/build"
ORIGINAL="$BACKUP_DIR/com.apple.MobileGestalt.$TIMESTAMP.plist"
PATCHED="$I7BR_WORKDIR/build/com.apple.MobileGestalt.patched.plist"
VERIFY="$I7BR_WORKDIR/build/com.apple.MobileGestalt.verify.plist"
REMOTE_CACHE='/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist'
REMOTE_BACKUP="/var/root/i7br/backup/mobilegestalt-$TIMESTAMP.plist"

device_scp_from "$REMOTE_CACHE" "$ORIGINAL"
plutil -lint "$ORIGINAL" >/dev/null
python3 "$ROOT/payloads/patch_mobilegestalt.py" "$ORIGINAL" "$PATCHED"
plutil -lint "$PATCHED" >/dev/null

device_ssh 'mkdir -p /var/root/i7br/backup'
device_scp_to "$PATCHED" '/var/root/i7br/com.apple.MobileGestalt.patched.plist'
device_ssh "cp '$REMOTE_CACHE' '$REMOTE_BACKUP' && dd if=/var/root/i7br/com.apple.MobileGestalt.patched.plist of='$REMOTE_CACHE'"
device_scp_from "$REMOTE_CACHE" "$VERIFY"
if ! cmp -s "$PATCHED" "$VERIFY"; then
    printf '写入后的 MobileGestalt 校验失败。\n' >&2
    exit 1
fi

printf '\nMobileGestalt 补丁已写入并回读验证。\n'
printf 'Mac 备份：%s\n手机备份：%s\n' "$ORIGINAL" "$REMOTE_BACKUP"

if [[ $REBOOT -eq 0 ]]; then
    printf '请完整重启手机验证激活状态。\n'
    exit 0
fi

printf '\n正在完整重启并等待激活状态...\n'
device_ssh 'reboot' >/dev/null 2>&1 || true
stop_device_tunnel
sleep 20
for attempt in {1..45}; do
    if state=$(ideviceinfo -k ActivationState 2>/dev/null); then
        case "$state" in
            Activated|FactoryActivated)
                printf '重启验证成功：%s\n' "$state"
                exit 0
                ;;
        esac
    fi
    sleep 2
done
printf '重启后未确认 Activated，请检查手机画面并保留备份。\n' >&2
exit 1
