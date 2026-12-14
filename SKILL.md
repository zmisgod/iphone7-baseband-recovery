---
name: iphone7-baseband-recovery
description: 在自有或获授权的 iPhone 7（iPhone9,1/9,3）因基带 BBNotReady、基带版本为空而无法激活时，使用 palera1n、MobileGestalt AP demotion 跨重启补丁和运行时 mobileactivationd/bindfs 回退进入主屏幕，并修复 SetupDone 配置引起的激活循环。用户提到 iPhone 7 基带损坏无法激活、BBNotReady、MobileGestalt、重启后激活丢失、palera1n 激活循环、WiFi 备用机时触发。
metadata:
  version: "2"
---

# iPhone 7 基带异常激活恢复

用于已经进入恢复流程的 iPhone 7。目标是保留数据，优先通过 MobileGestalt AP demotion 补丁跨重启保持激活，并保留运行时 `mobileactivationd` 回退和 Setup 循环修复能力。

## 边界

- 只操作用户自有或明确授权的设备。
- MobileGestalt AP demotion 补丁已在 iPhone9,1 / iOS 15.7.9 上通过完整重启验证，重启后为 `Activated`。
- MobileGestalt 补丁不是永久保证。系统升级、缓存重建或刷机可能使其失效。
- `mobileactivationd` 是运行时回退方案。完整重启、断电后再开机，需要重新越狱并运行激活脚本。
- 越狱本身仍不跨重启保留；激活保留不代表 SSH 或 Loader 仍存在。
- 不刷机、不抹除、不删除钥匙串、不清除设备密码。
- 不运行 Lockra1n 的 `prepare_lockra1n.sh`，也不使用其在线票据接口。
- Mac 弹出“更新或恢复”时选择取消。
- 如果设备存在归属不明的激活锁，停止操作。

## 文件

- `scripts/diagnose.sh`：读取型号、系统、激活和基带状态。
- `scripts/jailbreak.sh`：运行官方 palera1n rootless 流程并保存日志。
- `scripts/apply_mobilegestalt_patch.sh`：离线生成并应用跨重启 MobileGestalt 补丁，可用 `--reboot` 自动验证。
- `scripts/restore_mobilegestalt.sh`：从指定备份恢复 MobileGestalt 并回读校验。
- `scripts/run_runtime_bypass.sh`：应用运行时激活补丁、备份配置并恢复主屏幕。
- `scripts/fix_activation_loop.sh`：修复激活完成后再次跳回激活页面的循环。
- `scripts/restore_stock.sh`：卸载运行时补丁并恢复苹果原始激活服务。
- `payloads/apply_runtime.sh`：上传到手机执行的激活脚本。
- `payloads/restore_stock.sh`：上传到手机执行的恢复脚本。
- `payloads/patch_mobilegestalt.py`：iPhone 7 / iOS 15 的离线 AP demotion 补丁生成器。
- `payloads/mobileactivationd`：palera1n-legacy 的运行时补丁激活服务。
- `payloads/mount_bindfs.c` 和 `payloads/mount_bindfs.entitlements.plist`：临时 bindfs 挂载工具及权限。

## 依赖

macOS 需要：

- 官方 palera1n v2.4 或兼容版本，位于 `~/.local/bin/palera1n` 或 PATH。
- `ideviceinfo`、`idevicepair`、`iproxy`。
- `ssh`、`scp`、`expect`、`python3`、`curl`。
- Xcode 命令行工具，可通过 `xcrun --sdk iphoneos` 调用 clang。

只安装缺失组件。不要用第三方准备脚本覆盖 `/usr/local` 中已有库。

## 执行流程

### 1. 诊断

```bash
cd ~/.agents/skills/iphone7-baseband-recovery
bash scripts/diagnose.sh
```

典型匹配结果：

```text
ProductType: iPhone9,1
ProductVersion: 15.7.9
ActivationState: Unactivated
BasebandStatus: BBNotReady
BasebandVersion: 空
```

如果出现 `Invalid HostID`，先运行：

```bash
idevicepair pair
```

如果提示设备已设置密码，不要删除钥匙串或密码数据。先使用已越狱 SSH 通道恢复运行时状态。

### 2. 越狱

```bash
bash scripts/jailbreak.sh
```

这是交互式流程。让用户操作手机，不要连续按多次回车：

1. `Press Enter when ready for DFU mode` 时只按一次回车。
2. `Hold volume down + side button (4)` 出现时，立即同时按住音量下键和电源键。
3. 出现只按音量下键的倒计时后，只松开电源键，继续按住音量下键。
4. 成功进入 DFU 后屏幕全黑。
5. Apple Silicon Mac 在日志出现 `Checkmate!` 后需要立即拔插 USB。
6. 等到 `Booting Kernel...`，再回到 Mac 操作。

若出现 `status_exploit_timeout_error`，重新执行越狱，并确保在 `Checkmate!` 后立即拔插 USB。

### 3. 应用 MobileGestalt 跨重启补丁（推荐）

越狱后执行：

```bash
bash scripts/apply_mobilegestalt_patch.sh --reboot
```

不需要自动重启时执行：

```bash
bash scripts/apply_mobilegestalt_patch.sh
```

脚本从设备读取当前缓存，在 Mac 上离线生成补丁，分别备份到 Mac 和 `/var/root/i7br/backup/`，写入后再次读取并逐字节比较。`--reboot` 会执行完整重启，并等待 `Activated` 或 `FactoryActivated`。

已验证设备中，补丁只修改 `CacheData` 的 `0x730` 和 `0x738`，从 `0x01` 改为 `0x00`。脚本会限制型号为 iPhone9,1/9,3、缓存为 iOS 15，并要求补丁位置唯一；不满足条件时停止。

成功后，重启不需要重新越狱即可保持激活，但越狱 SSH 和 Loader 不会保留。系统升级或缓存重建后需要重新检查。

需要恢复原始缓存时：

```bash
bash scripts/restore_mobilegestalt.sh /path/to/original-com.apple.MobileGestalt.plist
```

如果 MobileGestalt 方法未生效，保留备份并使用下面的运行时回退。

### 4. 应用运行时激活（回退）

```bash
bash scripts/run_runtime_bypass.sh
```

脚本会：

- 建立 `iproxy 2222 44`，使用 palera1n 的 SSH 端口。
- 备份 `data_ark.plist` 和现有 purplebuddy 配置。
- 在数据分区创建 `/usr/libexec` 副本，仅替换副本中的 `mobileactivationd`。
- 使用 bindfs 把副本挂载到原路径，苹果原始系统分区保持不变。
- 写入 iOS 15 使用的 Setup 完成标记：`SetupDone`、`SetupFinishedAllSteps`、`SetupVersion=11`。
- 清理 cfprefsd 缓存并重启 SpringBoard。

成功标准：激活服务为 running、至少一份系统容器 `data_ark.plist` 为 `FactoryActivated`、SpringBoard 为 running，且 `/Applications/Setup.app/Setup` 不再持续运行。

### 5. 激活循环

如果用户每次完成激活后都返回激活页面：

```bash
bash scripts/fix_activation_loop.sh
```

正确键名是 `SetupDone`，不是 `SetupDoneKey`。不要把 purplebuddy 文件设为 `uchg`，修改后要结束 cfprefsd 并重启 SpringBoard。

不要屏蔽整个 `/Applications/Setup.app`；实测会使 SpringBoard 连续崩溃。如果已经存在该挂载，运行：

```bash
bash scripts/restore_stock.sh
```

然后重新越狱并应用运行时激活。

### 6. 恢复原始服务

```bash
bash scripts/restore_stock.sh
```

该命令卸载 bindfs、恢复原始 `mobileactivationd`、移除可能残留的 Setup.app 挂载并重启 SpringBoard。不会刷机或清除个人数据。

## 验证与交付

- 脚本必须通过 `bash -n`、`sh -n` 和 Python 编译检查。
- MobileGestalt 补丁生成器必须通过原始缓存、幂等性和字段一致性检查。
- 修改脚本后，在真实设备上验证 SSH、激活服务、SpringBoard 和 Setup 状态。
- 用户确认进入主屏幕后再结束任务。
- MobileGestalt 成功后，确认完整重启后的 `ActivationState` 为 `Activated`，并提醒系统升级可能重建缓存。
- 使用运行时回退时，提醒用户不要重启；重启后按“越狱 → 运行时激活”重新执行。
- 工作日志默认位于 `~/.iphone7-baseband-recovery/logs/`。

## 来源

- palera1n：https://palera.in/ 和 https://docs.palera.in/installing-palera1n/
- mobileactivationd 补丁：https://github.com/palera1n-legacy/palera1n-legacy ，提交 `9889daaee2e368ae867fa589c83719ca699ca854`。
- 补丁二进制 SHA-256：`8919fd4d3e10f4bbc4ac2cfd56eef75ee9b13521c38f27bc16adac9c4170a6ca`。
- MobileGestalt 原理与 PoC：https://github.com/hanakim3945/gestalt_hax 和 https://hanakim3945.github.io/posts/gestalthax/
- Python 补丁模式参考：https://github.com/Rust505/autoPatcher-mobilegestalt
- bindfs 权限参考：https://github.com/NyaMisty/mount_bindfs 。
