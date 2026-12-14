# iPhone 7 Baseband Recovery

一套用于 **iPhone 7 基带异常导致无法激活**的恢复工具与 Kimi Code Skill。

在设备符合 `BBNotReady`、基带版本为空、系统停留在激活界面的情况下，本项目通过 palera1n、MobileGestalt AP demotion 跨重启补丁和运行时 `mobileactivationd` 回退帮助设备进入主屏幕，并提供激活循环修复与原始文件恢复脚本。

> 本工具用于你自有或明确获授权的设备。它不会修复基带硬件，也不是完美越狱方案。MobileGestalt 补丁已验证可跨重启，但系统更新或缓存重建可能使其失效。

## 当前状态

- 已实测设备：iPhone 7（`iPhone9,1`）
- 已实测系统：iOS `15.7.9`（`19H365`）
- 已验证结果：完整重启后为 `Activated`，基带仍为 `BBNotReady`
- 推荐激活方式：**MobileGestalt AP demotion 跨重启补丁**
- 回退激活方式：`mobileactivationd` / bindfs 运行时绕过
- 越狱状态：重启后回到原生系统；激活保留不代表越狱 SSH 或 Loader 保留

其他 iPhone 7 型号或系统版本尚未逐一验证，请先备份并确认环境兼容性。

## 功能

- 读取设备型号、系统版本、激活状态和基带状态
- 引导执行 palera1n rootless 越狱
- 自动建立 palera1n SSH 通道（设备端口 `44`）
- 离线生成 MobileGestalt AP demotion 补丁，无需在线激活票据服务
- 自动备份、写入并回读校验 MobileGestalt
- 可选完整重启并自动检查 `Activated`
- 从指定备份恢复 MobileGestalt
- 自动编译并签名 bindfs 挂载工具
- 备份激活相关配置和 Setup 配置
- 在不改写原始系统分区的情况下应用运行时激活补丁
- 修复“激活完成后再次跳回激活页面”的循环
- 恢复苹果原始 `mobileactivationd` 和 SpringBoard
- 校验补丁 SHA-256，并记录执行日志

## 工作原理

### MobileGestalt 跨重启补丁

1. 使用 `checkm8` / palera1n 启动临时越狱环境。
2. 通过 `iproxy 2222 44` 读取当前 MobileGestalt 缓存。
3. 在 Mac 上离线定位唯一的 AP demotion 位并修改 `CacheData`。
4. 写回数据分区，回读并逐字节比较。
5. 完整重启后，`mobileactivationd` 将设备识别为 demoted 设备并跳过常规激活。

已实测缓存只修改 `0x730` 和 `0x738` 两个字节，均为 `0x01 → 0x00`。其他 plist 字段保持不变。系统升级或缓存重建可能清除这些修改。

### 运行时回退

如果 MobileGestalt 方法不适用，可以在数据分区创建 `/usr/libexec` 副本，只替换副本中的 `mobileactivationd`，再用 bindfs 临时挂载到原路径。该回退不会改写原始系统卷，但完整重启后需要重新越狱并应用。

## 使用前准备

### 硬件

- iPhone 7
- 一台直接连接设备的 Mac
- 可靠的 Lightning 数据线
- Apple Silicon Mac 建议使用 USB-A to Lightning 线，必要时配合 USB-C 转 USB-A 适配器

### 软件

- 官方 [palera1n](https://palera.in/)
- Xcode / iPhoneOS SDK，可通过 `xcrun --sdk iphoneos` 调用
- `ideviceinfo`、`idevicepair`
- `iproxy`
- `ssh`、`scp`、`expect`、`python3`
- `shasum`、`plutil`

palera1n 安装说明：<https://docs.palera.in/installing-palera1n/>

常用的设备通信工具可通过 Homebrew 安装：

```bash
brew install libimobiledevice libusbmuxd
```

只安装缺失组件。不要用第三方准备脚本覆盖 `/usr/local` 中已有库。

## 快速开始

### 1. 获取项目

```bash
git clone https://github.com/zmisgod/iphone7-baseband-recovery.git
cd iphone7-baseband-recovery
```

如果已经作为用户级 Kimi Code Skill 安装，也可以位于：

```bash
cd ~/.agents/skills/iphone7-baseband-recovery
```

### 2. 诊断设备

```bash
bash scripts/diagnose.sh
```

典型匹配结果：

```text
ProductType: iPhone9,1
ProductVersion: 15.7.9
ActivationState: Unactivated
BasebandVersion: <empty>
BasebandStatus: BBNotReady
```

如果出现 `Invalid HostID`，先尝试：

```bash
idevicepair pair
```

如果提示设备已设置密码，不要删除密码或钥匙串。已越狱设备可以直接通过 SSH 继续恢复。

### 3. 执行越狱

```bash
bash scripts/jailbreak.sh
```

这是交互式流程，需要操作手机：

1. `Press Enter when ready for DFU mode` 出现时，只按一次回车。
2. `Hold volume down + side button (4)` 出现时，立即同时按住**音量下键和电源键**。
3. 出现只按音量下键的倒计时后，**只松开电源键**，继续按住音量下键。
4. 成功进入 DFU 后，手机屏幕应保持全黑。
5. Apple Silicon Mac 在出现 `Checkmate!` 后，立即拔插一次 USB。
6. 等待终端显示 `Booting Kernel...`。

如果 Mac 弹出“更新或恢复”，请选择**取消**。

### 4. 应用 MobileGestalt 跨重启补丁（推荐）

越狱到 `Booting Kernel...` 后执行：

```bash
bash scripts/apply_mobilegestalt_patch.sh --reboot
```

脚本会备份当前缓存、离线生成补丁、写入并回读校验，然后完整重启。成功时输出：

```text
重启验证成功：Activated
```

只应用补丁、稍后自行重启：

```bash
bash scripts/apply_mobilegestalt_patch.sh
```

恢复原始 MobileGestalt：

```bash
bash scripts/restore_mobilegestalt.sh /path/to/original-com.apple.MobileGestalt.plist
```

### 5. 使用运行时激活回退

如果 MobileGestalt 方法未生效，可以执行：

```bash
bash scripts/run_runtime_bypass.sh
```

成功日志包含 `FactoryActivated`、SpringBoard `state = running` 和 `Runtime bypass active.`，且 Setup 不再持续运行。该回退在完整重启后需要重新执行。

## 激活循环修复

如果每次完成激活后又跳回激活页面：

```bash
bash scripts/fix_activation_loop.sh
```

iOS 15 使用的关键配置包括：

- `SetupDone = true`
- `SetupFinishedAllSteps = true`
- `SetupVersion = 11`

正确键名是 `SetupDone`，不是 `SetupDoneKey`。修改后需要清理 `cfprefsd` 缓存并重启 SpringBoard。

## 恢复苹果原始服务

如需撤销本次运行时补丁：

```bash
bash scripts/restore_stock.sh
```

该脚本会：

- 卸载 `/usr/libexec` 的 bindfs 挂载
- 移除可能残留的 `/Applications/Setup.app` 挂载
- 恢复苹果原始 `mobileactivationd`
- 重启 SpringBoard

它不会刷机、抹除设备或清除个人数据。

## 重启与越狱状态

MobileGestalt 补丁已在真机上通过完整重启验证，重启后 `ActivationState` 为 `Activated`。无需为了使用主屏幕而重新越狱。

palera1n 越狱本身不跨重启保留。重启后 Loader、SSH 和运行时补丁消失是预期现象。只有需要重新修改系统文件或使用越狱功能时，才重新执行：

```bash
bash scripts/jailbreak.sh
```

如果使用运行时回退，重启后还需执行 `bash scripts/run_runtime_bypass.sh`。系统更新、刷机或 MobileGestalt 缓存重建后，应重新检查激活状态。

## 常见问题

| 问题 | 处理方法 |
| --- | --- |
| `Invalid HostID` | 运行 `idevicepair pair`；不要删除设备密码数据 |
| 多次 `Whoops, device did not enter DFU mode` | 双键倒计时出现后立即按键，切换单键倒计时时只松电源键；不要重复按回车 |
| `status_exploit_timeout_error` | 重新执行越狱，在 `Checkmate!` 后立即拔插 USB |
| SSH 连接被拒绝或重置 | 确认转发目标是设备端口 `44`，不是传统 OpenSSH 的 `22` |
| 重启后 Loader 或越狱 SSH 消失 | 这是预期现象；若主屏幕仍可用，说明 MobileGestalt 激活补丁独立保留 |
| MobileGestalt 重启后仍未激活 | 保留日志与备份，重新越狱后恢复缓存或使用运行时回退 |
| 激活完成后反复返回激活页面 | 执行 `bash scripts/fix_activation_loop.sh` |
| 屏蔽 Setup.app 后 SpringBoard 崩溃 | 立即执行 `bash scripts/restore_stock.sh`，不要继续屏蔽整个应用 |
| Mac 组件被第三方准备脚本替换 | 停止运行该脚本，使用原包管理器恢复对应组件 |

## 备份与日志

Mac 端默认目录：

```text
~/.iphone7-baseband-recovery/
├── backups/ # 原始 MobileGestalt 缓存
├── build/   # 编译工具与补丁输出
└── logs/    # 越狱、SSH 和激活日志
```

手机端默认目录：

```text
/var/root/i7br/
├── backup/          # 带时间戳的原始配置备份
├── libexec-overlay/ # 数据分区中的运行时副本
└── ...              # 上传的恢复组件
```

## 项目结构

```text
.
├── SKILL.md
├── README.md
├── scripts/
│   ├── diagnose.sh
│   ├── jailbreak.sh
│   ├── apply_mobilegestalt_patch.sh
│   ├── restore_mobilegestalt.sh
│   ├── run_runtime_bypass.sh
│   ├── fix_activation_loop.sh
│   ├── restore_stock.sh
│   └── device_ssh.sh
└── payloads/
    ├── patch_mobilegestalt.py
    ├── mobileactivationd
    ├── mount_bindfs.c
    ├── mount_bindfs.entitlements.plist
    ├── com.apple.purplebuddy.plist
    ├── apply_runtime.sh
    └── restore_stock.sh
```

## 作为 Kimi Code Skill 使用

将项目放到：

```text
~/.agents/skills/iphone7-baseband-recovery/
```

然后可以直接向 Kimi Code 描述：

```text
使用 iphone7-baseband-recovery 处理这台 iPhone 7 的基带激活问题。
```

详细执行约束和 Agent 操作说明见 [SKILL.md](SKILL.md)。

## 安全说明

- 仅用于自有或获授权设备。
- 不用于归属不明的激活锁设备。
- 不刷机、不抹除、不删除钥匙串、不清除设备密码。
- 不要屏蔽整个 `/Applications/Setup.app`，实测会导致 SpringBoard 连续崩溃。
- 不要运行来源不明的“准备脚本”，尤其是会删除 `/usr/local` 组件或 `~/.ssh/known_hosts` 的脚本。
- 操作期间保持设备电量充足并避免意外断开 USB。

## 组件来源

- palera1n：<https://palera.in/>
- palera1n 文档：<https://docs.palera.in/installing-palera1n/>
- mobileactivationd 补丁：[palera1n-legacy](https://github.com/palera1n-legacy/palera1n-legacy)，提交 `9889daaee2e368ae867fa589c83719ca699ca854`
- 补丁 SHA-256：`8919fd4d3e10f4bbc4ac2cfd56eef75ee9b13521c38f27bc16adac9c4170a6ca`
- MobileGestalt 原理与 PoC：[hanakim3945/gestalt_hax](https://github.com/hanakim3945/gestalt_hax)、[GestaltHax 文章](https://hanakim3945.github.io/posts/gestalthax/)
- Python 补丁模式参考：[Rust505/autoPatcher-mobilegestalt](https://github.com/Rust505/autoPatcher-mobilegestalt)
- bindfs 权限参考：[NyaMisty/mount_bindfs](https://github.com/NyaMisty/mount_bindfs)

第三方组件的权利与许可证归各自作者所有。
