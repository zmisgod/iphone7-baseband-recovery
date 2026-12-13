#!/bin/bash
set -euo pipefail

WORKDIR="${I7BR_WORKDIR:-$HOME/.iphone7-baseband-recovery}"
mkdir -p "$WORKDIR/logs"

if command -v palera1n >/dev/null 2>&1; then
    PALERA1N=$(command -v palera1n)
elif [[ -x "$HOME/.local/bin/palera1n" ]]; then
    PALERA1N="$HOME/.local/bin/palera1n"
else
    printf '未找到 palera1n。请按官方文档安装：https://docs.palera.in/installing-palera1n/\n' >&2
    exit 1
fi

cat <<'EOF'
iPhone 7 DFU 操作：
1. Press Enter 出现时只按一次回车。
2. 双键倒计时 (4) 出现时立即同时按住音量下键和电源键。
3. 单键倒计时出现后只松开电源键，继续按住音量下键。
4. Apple Silicon Mac 看到 Checkmate! 后立即拔插 USB。
5. 等待 Booting Kernel...，再运行运行时激活脚本。
EOF

"$PALERA1N" -l -S 2>&1 | tee "$WORKDIR/logs/jailbreak.log"
