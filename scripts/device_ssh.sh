#!/bin/bash

I7BR_LOCAL_PORT="${I7BR_LOCAL_PORT:-2222}"
I7BR_DEVICE_PORT="${I7BR_DEVICE_PORT:-44}"
I7BR_SSH_PASSWORD="${I7BR_SSH_PASSWORD:-alpine}"
I7BR_WORKDIR="${I7BR_WORKDIR:-$HOME/.iphone7-baseband-recovery}"
I7BR_IPROXY_PID=""

mkdir -p "$I7BR_WORKDIR/logs"

require_local_tools() {
    local tool
    for tool in expect ssh scp iproxy lsof; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            printf '缺少命令：%s\n' "$tool" >&2
            return 1
        fi
    done
}

device_ssh() {
    local remote_command="$1"
    I7BR_REMOTE_COMMAND="$remote_command" I7BR_PASSWORD="$I7BR_SSH_PASSWORD" I7BR_PORT="$I7BR_LOCAL_PORT" expect -c '
        set timeout 35
        spawn ssh -6 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=5 -p $env(I7BR_PORT) root@::1 $env(I7BR_REMOTE_COMMAND)
        expect "password:"
        send "$env(I7BR_PASSWORD)\r"
        expect eof
        catch wait result
        exit [lindex $result 3]
    '
}

device_scp_to() {
    local source_path="$1"
    local destination_path="$2"
    I7BR_SOURCE="$source_path" I7BR_DESTINATION="$destination_path" I7BR_PASSWORD="$I7BR_SSH_PASSWORD" I7BR_PORT="$I7BR_LOCAL_PORT" expect -c '
        set timeout 45
        spawn scp -O -6 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -P $env(I7BR_PORT) $env(I7BR_SOURCE) root@\[::1\]:$env(I7BR_DESTINATION)
        expect "password:"
        send "$env(I7BR_PASSWORD)\r"
        expect eof
        catch wait result
        exit [lindex $result 3]
    '
}

device_scp_from() {
    local source_path="$1"
    local destination_path="$2"
    I7BR_SOURCE="$source_path" I7BR_DESTINATION="$destination_path" I7BR_PASSWORD="$I7BR_SSH_PASSWORD" I7BR_PORT="$I7BR_LOCAL_PORT" expect -c '
        set timeout 45
        spawn scp -O -6 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o PreferredAuthentications=password -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -P $env(I7BR_PORT) root@\[::1\]:$env(I7BR_SOURCE) $env(I7BR_DESTINATION)
        expect "password:"
        send "$env(I7BR_PASSWORD)\r"
        expect eof
        catch wait result
        exit [lindex $result 3]
    '
}

start_device_tunnel() {
    require_local_tools
    if ! lsof -nP -iTCP:"$I7BR_LOCAL_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
        iproxy "$I7BR_LOCAL_PORT" "$I7BR_DEVICE_PORT" >"$I7BR_WORKDIR/logs/iproxy.log" 2>&1 &
        I7BR_IPROXY_PID=$!
    fi

    local attempt
    for attempt in {1..15}; do
        if device_ssh true >/dev/null 2>&1; then
            return 0
        fi
        sleep 1
    done

    printf '无法连接越狱后的 SSH。确认 palera1n 已到 Booting Kernel，且设备端口为 %s。\n' "$I7BR_DEVICE_PORT" >&2
    return 1
}

stop_device_tunnel() {
    if [[ -n "$I7BR_IPROXY_PID" ]]; then
        kill "$I7BR_IPROXY_PID" >/dev/null 2>&1 || true
        wait "$I7BR_IPROXY_PID" >/dev/null 2>&1 || true
        I7BR_IPROXY_PID=""
    fi
}
