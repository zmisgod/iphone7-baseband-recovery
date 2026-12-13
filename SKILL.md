---
name: iphone7-baseband-recovery
description: 在自有或获授权的 iPhone 7（iPhone9,1/9,3）因基带 BBNotReady、基带版本为空而无法激活时，使用 palera1n 和运行时 mobileactivationd/bindfs 补丁进入主屏幕，并修复 SetupDone 配置引起的激活循环。用户提到 iPhone 7 基带损坏无法激活、BBNotReady、palera1n 激活循环、WiFi 备用机或恢复此运行时绕过时使用。
metadata:
  version: "1"
---

# iPhone 7 基带异常激活恢复

用于已经进入恢复流程的 iPhone 7。目标是保留数据，在本次启动中绕过由基带异常导致的激活失败并恢复 SpringBoard。

## 边界

- 只操作用户自有或明确授权的设备。
- 当前方案是**运行时绕过**。完整重启、断电后再开机，都需要重新越狱并运行激活脚本。
- 本 skill 没有已验证的永久激活方案。不要宣称可以重启后直接进入系统。
- 不刷机、不抹除、不删除钥匙串、不清除设备密码。
- 不运行 Lockra1n 的 `prepare_lockra1n.sh`，也不使用其在线票据接口。
- Mac 弹出“更新或恢复”时选择取消。
- 如果设备存在归属不明的激活锁，停止操作。

## 文件

- `scripts/diagnose.sh`：读取型号、系统、激活和基带状态。
- `scripts/jailbreak.sh`：运行官方 palera1n rootless 流程并保存日志。
- `scripts/run_runtime_bypass.sh`：越狱后应用运行时激活补丁、备份配置并恢复主屏幕。
- `scripts/fix_activation_loop.sh`：修复激活完成后再次跳回激活页面的循环。
- `scripts/restore_stock.sh`：卸载运行时补丁并恢复苹果原始激活服务。
- `payloads/apply_runtime.sh`：上传到手机执行的激活脚本。
- `payloads/restore_stock.sh`：上传到手机执行的恢复脚本。
- `payloads/mobileactivationd`：palera1n-legacy 的补丁激活服务。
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

### 3. 应用运行时激活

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

### 4. 激活循环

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

### 5. 恢复原始服务

```bash
bash scripts/restore_stock.sh
```

该命令卸载 bindfs、恢复原始 `mobileactivationd`、移除可能残留的 Setup.app 挂载并重启 SpringBoard。不会刷机或清除个人数据。

## 验证与交付

- 脚本必须通过 `bash -n` 和 `sh -n` 检查。
- 修改脚本后，在真实设备上验证 SSH、激活服务、SpringBoard 和 Setup 状态。
- 用户确认进入主屏幕后再结束任务。
- 提醒用户不要重启；重启后按“越狱 → 运行时激活”重新执行。
- 工作日志默认位于 `~/.iphone7-baseband-recovery/logs/`。

## 来源

- palera1n：https://palera.in/ 和 https://docs.palera.in/installing-palera1n/
- mobileactivationd 补丁：https://github.com/palera1n-legacy/palera1n-legacy ，提交 `9889daaee2e368ae867fa589c83719ca699ca854`。
- 补丁二进制 SHA-256：`8919fd4d3e10f4bbc4ac2cfd56eef75ee9b13521c38f27bc16adac9c4170a6ca`。
- bindfs 权限参考：https://github.com/NyaMisty/mount_bindfs 。
