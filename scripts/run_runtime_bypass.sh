#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
source "$ROOT/scripts/device_ssh.sh"

EXPECTED_DEMON_HASH='8919fd4d3e10f4bbc4ac2cfd56eef75ee9b13521c38f27bc16adac9c4170a6ca'
ACTUAL_DEMON_HASH=$(shasum -a 256 "$ROOT/payloads/mobileactivationd" | awk '{print $1}')
if [[ "$ACTUAL_DEMON_HASH" != "$EXPECTED_DEMON_HASH" ]]; then
    printf 'mobileactivationd 补丁校验失败。\n' >&2
    exit 1
fi
plutil -lint "$ROOT/payloads/com.apple.purplebuddy.plist" >/dev/null

mkdir -p "$I7BR_WORKDIR/build"
MOUNT_BINDFS="$I7BR_WORKDIR/build/mount_bindfs"
if [[ ! -x "$MOUNT_BINDFS" || "$ROOT/payloads/mount_bindfs.c" -nt "$MOUNT_BINDFS" ]]; then
    SDK_PATH=$(xcrun --sdk iphoneos --show-sdk-path)
    xcrun --sdk iphoneos clang -arch arm64 -isysroot "$SDK_PATH" -miphoneos-version-min=15.0 "$ROOT/payloads/mount_bindfs.c" -o "$MOUNT_BINDFS"
fi

start_device_tunnel
trap stop_device_tunnel EXIT

device_ssh 'id'
device_ssh 'mkdir -p /var/root/i7br'
device_scp_to "$ROOT/payloads/mobileactivationd" '/var/root/i7br/mobileactivationd.patched'
device_scp_to "$MOUNT_BINDFS" '/var/root/i7br/mount_bindfs'
device_scp_to "$ROOT/payloads/mount_bindfs.entitlements.plist" '/var/root/i7br/mount_bindfs.entitlements.plist'
device_scp_to "$ROOT/payloads/com.apple.purplebuddy.plist" '/var/root/i7br/com.apple.purplebuddy.plist'
device_scp_to "$ROOT/payloads/apply_runtime.sh" '/var/root/i7br/apply_runtime.sh'

LOG="$I7BR_WORKDIR/logs/apply-runtime-$(date +%Y%m%d-%H%M%S).log"
device_ssh 'sh /var/root/i7br/apply_runtime.sh' 2>&1 | tee "$LOG"
printf '\n日志：%s\n' "$LOG"
