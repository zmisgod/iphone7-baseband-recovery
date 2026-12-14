#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
source "$ROOT/scripts/device_ssh.sh"

if [[ $# -ne 1 || ! -f ${1:-} ]]; then
    printf '用法：%s /path/to/original-com.apple.MobileGestalt.plist\n' "$0" >&2
    exit 2
fi
BACKUP=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
plutil -lint "$BACKUP" >/dev/null

start_device_tunnel
trap stop_device_tunnel EXIT

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
REMOTE_CACHE='/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist'
REMOTE_CURRENT="/var/root/i7br/backup/mobilegestalt-before-restore-$TIMESTAMP.plist"
VERIFY="$I7BR_WORKDIR/build/com.apple.MobileGestalt.restore-verify.plist"

device_scp_to "$BACKUP" '/var/root/i7br/com.apple.MobileGestalt.restore.plist'
device_ssh "cp '$REMOTE_CACHE' '$REMOTE_CURRENT' && dd if=/var/root/i7br/com.apple.MobileGestalt.restore.plist of='$REMOTE_CACHE'"
device_scp_from "$REMOTE_CACHE" "$VERIFY"
if ! cmp -s "$BACKUP" "$VERIFY"; then
    printf '恢复后的 MobileGestalt 校验失败。\n' >&2
    exit 1
fi
printf 'MobileGestalt 已恢复并回读验证。当前文件备份：%s\n' "$REMOTE_CURRENT"
printf '请完整重启手机。\n'
