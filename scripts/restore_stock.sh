#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
source "$ROOT/scripts/device_ssh.sh"

start_device_tunnel
trap stop_device_tunnel EXIT

device_ssh 'mkdir -p /var/root/i7br'
device_scp_to "$ROOT/payloads/restore_stock.sh" '/var/root/i7br/restore_stock.sh'
device_ssh 'sh /var/root/i7br/restore_stock.sh'
