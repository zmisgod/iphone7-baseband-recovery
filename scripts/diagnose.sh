#!/bin/bash
set -u

printf 'Mac: %s, %s\n' "$(uname -m)" "$(sw_vers -productVersion)"

if ! command -v ideviceinfo >/dev/null 2>&1; then
    printf '缺少 ideviceinfo，请先安装 libimobiledevice。\n' >&2
    exit 1
fi

print_key() {
    local key="$1"
    local value
    value=$(ideviceinfo -k "$key" 2>&1)
    local status=$?
    if [[ $status -ne 0 ]]; then
        printf '%s: %s\n' "$key" "$value"
        return $status
    fi
    printf '%s: %s\n' "$key" "${value:-<empty>}"
}

failed=0
for key in ProductType ProductVersion HardwareModel ActivationState BasebandVersion BasebandStatus; do
    print_key "$key" || failed=1
done

if [[ $failed -ne 0 ]]; then
    printf '\n读取失败时先运行 idevicepair pair。若提示已设置密码，不要删除密码或钥匙串。\n' >&2
fi

if command -v palera1n >/dev/null 2>&1; then
    printf 'palera1n: %s\n' "$(command -v palera1n)"
elif [[ -x "$HOME/.local/bin/palera1n" ]]; then
    printf 'palera1n: %s\n' "$HOME/.local/bin/palera1n"
else
    printf 'palera1n: 未安装\n'
fi

printf '\nUSB 设备：\n'
ioreg -p IOUSB -w 0 | grep -E 'iPhone|Apple Mobile Device|DFU|Recovery' || true
