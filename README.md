# MeiMacPlus

[![Release](https://github.com/mei-pub/MeiMacPlus/actions/workflows/release.yml/badge.svg)](https://github.com/mei-pub/MeiMacPlus/actions/workflows/release.yml)
[![Latest release](https://img.shields.io/github/v/release/mei-pub/MeiMacPlus)](https://github.com/mei-pub/MeiMacPlus/releases)

**Mac 增强工具集：按住 ⌘Q 防误退 + 保持清醒 + 鼠标平滑滚动 + Lua 脚本扩展。** macOS 菜单栏常驻。

⌘Q 防误退的灵感来自开源项目 [SlowQuitApps](https://github.com/dteoh/SlowQuitApps)（GPL-2.0）的行为设计；
鼠标平滑滚动的灵感来自 [Mos](https://github.com/Caldis/Mos)（CC BY-NC 4.0）的功能设计；
Lua 脚本能力内嵌了 [Hammerspoon](https://www.hammerspoon.org) 1.1.1 的官方运行时（MIT，详见
[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)）。
本项目是**独立的 Swift 实现**（未复制任何上述项目的代码），采用 MIT 许可证发布。

## 功能

### 退出保护（⌘Q 防误触）

- **按住才退出**：全局拦截 ⌘Q，需按住设定时长（默认 1 秒）应用才会退出，彻底避免误触。
- **可视化倒计时浮层**：按住时屏幕中央显示玻璃质感圆环进度 + 剩余时间 + 目标应用图标。
- **菜单栏开关**：一键启用/暂停退出保护（菜单栏图标随状态变化）。
- **白名单**：从运行中的应用添加或手输 Bundle ID，可切换"仅保护列表应用"模式。

### 保持清醒（Keep Awake）

- **未合盖 — 屏幕常亮**：屏幕不再自动黑屏，无需唤醒，系统不断网、程序持续运行
  （通过进程内 `PreventUserIdleDisplaySleep` 断言实现，Caffeine/Awayke 同款机制）。
- **合盖 — 仅熄屏、不锁屏**：合上盖子屏幕熄灭，但系统**不休眠、不断网**，所有程序正常运行
  （下载、转码、远程访问都不中断）；重新开盖**直接回到桌面，无需输入密码**。
- **虚拟显示器机制**：开启时系统会创建一块 1920×1080 虚拟显示器（CGVirtualDisplay，
  BetterDummy 同款技术）。合盖时会话迁移到它上面，内部屏的关闭只是"切换显示"而非
  "睡眠"，因此不会触发锁屏。它在显示器设置与录屏画面中可见属正常；关闭开关或退出
  App 即自动消失。
- **为什么不用系统锁屏设置**：macOS 26.2 的锁屏密码写入通道存在系统级故障（GUI、root、
  `sysadminctl`、配置描述文件全部写不进，`MKBDeviceSetGracePeriod error -14`）。虚拟显示
  器方案完全绕开这条故障通道。App 内置自愈机制，未来通道修复后"关锁屏"会自动生效。
- **一次授权**：首次开启需输入管理员密码，安装一个极小的后台特权助手；之后开/关即时生效。
- **状态即真相**：合盖行为写入系统电源管理（`pmset disablesleep`），重启、退出 App 均保持；
  App 启动时从系统读取真实状态同步开关。关闭开关即全部恢复系统默认。
- ⚠️ 注意：开启期间系统不会自动或手动休眠（苹果菜单"睡眠"仅熄屏）；电池模式请留意散热；
  若同时运行其他防休眠工具（如 Awayke）会互相覆盖同一设置。

### 鼠标滚动增强

- **平滑滚动**：拦截滚轮鼠标的"一格一跳"事件，指数缓动插值成连续小步，
  手感接近触控板的惯性滑行。时长（100–1000ms）与每格距离增益（×0.5–3.0）可调。
- **独立反转方向**：垂直/水平分别设置，只对滚轮鼠标生效——
  鼠标反转成"自然滚动"、触控板保持原样，一机两用不打架。
- **应用黑名单**：游戏、终端等对滚动事件敏感的应用可排除，保持原生手感。
- **滚动监视器**：实时查看滚轮事件、引擎决策与合成输出，调手感利器。
- **触控板/妙控鼠标零干扰**：连续滚动事件直接放行，不做任何处理。
- 与 Mos、Smooze 等同类工具同时运行会互相干扰，启动时自动提醒只开一个。

### Lua 脚本扩展（Hammerspoon 兼容）

- **完整 hs.* 运行时**：内嵌 Hammerspoon 官方 Lua 运行时（LuaSkin + 全部 92 个原生模块，
  不裁剪——网络、WebView、MIDI、串口等一个不少），你的 `init.lua` 与 Spoons 直接可用——
  窗口管理、快捷键、事件自动化、菜单栏、通知……生态与社区脚本全部兼容。
  API 文档：[hammerspoon.org/docs](https://www.hammerspoon.org/docs/)（应用内也有脚本帮助窗口）。
- **脚本目录兼容 Hammerspoon**：默认直接读取 `~/.hammerspoon`（原样复用，不写入）；
  没有该目录时使用 `~/Library/Application Support/MeiMacPlus/Scripts/`，并生成带注释的示例
  `init.lua`；可在设置里换成任意目录（含隐藏文件夹）并记住，改动即时生效。
- **脚本帮助窗口**：内置入门指南、模块总览、完整 API 参考与官方 Spoon 说明，
  全部带中文翻译，可检索；与内嵌运行时版本严格一致。
- **内置官方 Spoon 库**：89 个官方 Spoon 全部内置、默认关闭。在设置 → 脚本里按需开启，
  每个都有中文使用说明；快捷键型 Spoon 可直接在表格里配置修饰键与按键，改动即时生效。
- **脚本控制台**：实时日志流 + REPL 输入行，随时试代码、看报错；`hs.openConsole()` 可直达。
- **一键重载**：菜单栏或设置里重载脚本（等价 `hs.reload()`）。
- **行为选项**：Dock 图标、菜单栏图标、控制台置顶，对应 Hammerspoon 偏好设置里的同名开关。
- **自动化入口**：`hammerspoon://` 与 `meimacplus://` URL scheme、系统服务
  「Send to MeiMacPlus」（把选中文本交给脚本）、AppleScript 的 `execute lua code`
  （需脚本里先 `hs.allowAppleScript(true)`）。
- **默认关闭**：在设置 → 脚本中开启。
- **权限归属**：脚本触发的系统权限弹窗（辅助功能/屏幕录制等）以 MeiMacPlus 名义出现，
  与你已授权的 Hammerspoon 互不影响。
- 与 Hammerspoon 同时运行时全局快捷键可能冲突（Carbon 注册互斥），启动时会提醒。

### 通用

- **可视化设置窗口**：时长滑块、浮层开关、白名单管理、鼠标滚动调节。
- **开机常驻**：基于 `SMAppService`（macOS 13+）的开机自动启动。
- **辅助功能权限引导**：首次启动逐步引导授权，授权后自动继续。
- **单实例**：重复启动会激活已运行实例。
- **中英双语**界面。

## 系统要求

- macOS 13.0 (Ventura) 或更高
- 辅助功能权限（系统设置 → 隐私与安全性 → 辅助功能）——退出保护需要
- 管理员密码（仅首次开启「保持清醒」时需要一次）

## 安装

从 [Releases](https://github.com/mei-pub/MeiMacPlus/releases) 下载最新 DMG（CI 自动构建）：

1. 挂载 DMG，将 MeiMacPlus 拖入 Applications 文件夹。
2. 首次启动按引导授予辅助功能权限。
3. （可选）在菜单栏勾选「开机自动启动」。

**签名**：CI 配置了签名密钥后，DMG 为 Developer ID 签名 + 公证，可直接打开；
尚未配置时为 ad-hoc 签名，首次打开需右键 → 打开（或在系统设置中放行）。
每个 Release 页会标明当次属于哪种。配置方法见 [docs/DISTRIBUTION.md](docs/DISTRIBUTION.md)。

**校验下载**（把 DMG 和 `.sha256` 文件放在同一目录）：

```bash
shasum -a 256 -c MeiMacPlus-x.y.z.dmg.sha256
```

发布流程：`git tag vX.Y.Z && git push origin vX.Y.Z` → CI 自动测试、构建、打 DMG
（配了签名密钥时还会签名并公证）并附到 GitHub Release。详见 [docs/DISTRIBUTION.md](docs/DISTRIBUTION.md)。

## 保持清醒是如何工作的

合盖休眠在 macOS 中属于 *demand sleep*，用户态电源断言（IOPMAssertion）无法阻止；
唯一可靠的开关是系统电源管理设置 `pmset -a disablesleep 1`，而它需要 root 权限。

因此 MeiMacPlus 采用**特权助手**架构：

```
MeiMacPlus.app
├── Contents/MacOS/MeiMacPlus            ← 菜单栏应用
└── Contents/Library/LaunchDaemons/MeiMacPlusHelper   ← 特权助手（随包分发）

安装后（仅首次开启时授权一次）：
/Library/PrivilegedHelperTools/com.meimacplus.helper  ← 助手二进制
/Library/LaunchDaemons/com.meimacplus.helper.plist    ← launchd 配置（按需启动）
```

- App 与助手通过 XPC 通信，助手只暴露一个动作：执行 `pmset -a disablesleep 0|1` 并读回验证。
- 助手按需启动（MachServices），无 KeepAlive，不常驻、不耗资源。
- **安全模型**：助手校验连接方的代码签名有效且指定标识符为 `com.meimacplus.MeiMacPlus`，
  其他进程一律拒绝并记录日志。选择手动安装（经典 SMJobBless 布局）而非 SMAppService，
  是因为后者在每次重建/重签后校验失效，会反复要求重新授权。
- **读取不需要权限**：App 直接跑 `pmset -g` 同步开关真实状态。

### 卸载与手动恢复

卸载 App 不会自动移除助手（它是惰性的，仅在被连接时短暂运行）。如需彻底清理：

```bash
sudo launchctl bootout system/com.meimacplus.helper
sudo rm /Library/LaunchDaemons/com.meimacplus.helper.plist /Library/PrivilegedHelperTools/com.meimacplus.helper
```

若卸载时「保持清醒」仍处于开启状态，恢复系统默认：

```bash
sudo pmset -a disablesleep 0
```

## 构建与测试

```bash
# 首次准备：拉取内嵌的 Hammerspoon 运行时（pin 版本 + sha256 校验）
./scripts/fetch_hs_runtime.sh

# 构建（本仓库自带 Xcode 工程，含 App / Tests / Helper 三个 target）
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project MeiMacPlus.xcodeproj -scheme MeiMacPlus \
  -configuration Release -derivedDataPath build/DerivedData build

# 单元测试（本地务必用这个脚本：稳定身份签名测试宿主，避免每次构建后重复弹权限窗）
./scripts/test_dev.sh

# 日常开发（Release 构建 + 用稳定的自签名身份重签，保持 TCC 授权不丢）
./scripts/make_dev_identity.sh   # 首次
./scripts/build_dev.sh --relaunch

# 生成图标 / 重新打 DMG
./scripts/make_iconset.sh build/appicon_1024.png
./scripts/make_dmg.sh
```

## 配置

设置持久化在 `com.meimacplus.MeiMacPlus` 域，键名与 SlowQuitApps 习惯对齐：
`enabled`、`delay`（毫秒）、`displayOverlay`、`whitelist`（Bundle ID 数组）、`invertList`、
`keepAwakeOnLidClose`；滚动：`scrollEnabled`、`scrollSmoothEnabled`、`scrollDurationMS`、
`scrollGain`、`scrollReverseVertical`、`scrollReverseHorizontal`、`scrollBlacklist`；
脚本：`scriptEnabled`、`scriptCustomPath`、`spoonsEnabled`、`spoonsTriggers`；
行为：`dockIconVisible`、`menuBarIconVisible`、`consoleOnTop`。

```bash
# 例：按住 2 秒才退出
defaults write com.meimacplus.MeiMacPlus delay -int 2000
```

> 由 MeiQuitManage（1.0）更名而来。Bundle ID 变更，旧版本的设置与授权不会自动迁移。

## 架构概览

| 模块 | 职责 |
| --- | --- |
| `CmdQInterceptor` | CGEventTap 会话级事件拦截（需辅助功能权限，非沙盒） |
| `HoldEngine` | 纯逻辑按住状态机（可注入时钟，单元测试覆盖） |
| `InterceptPolicy` | 白名单/反转模式决策（纯函数） |
| `OverlayWindowController` | 非激活式倒计时浮层（SwiftUI + NSPanel） |
| `KeepAwakeManager` | 保持清醒客户端（pmset 读取解析 + XPC 调用 + 助手安装） |
| `VirtualDisplayManager` | 保持清醒用的虚拟显示器（合盖时会话迁到它上面，内部屏关闭不触发锁屏） |
| `MeiMacPlusHelper` | 特权助手守护进程（root XPC 服务，pmset 写入 + 客户端签名校验） |
| `MenuBarController` | 菜单栏图标与菜单 |
| `LoginItemManager` | SMAppService 开机启动 |
| `Scroll/` | 滚轮平滑：`ScrollEngine`（拦截、插值调度、合成发送）、`ScrollPolicy`（纯函数决策）、`ScrollSmoother`（插值）、`ScrollMonitorStore`（监视数据） |
| `LuaRuntime` / `HSMJStubs` | 内嵌 Hammerspoon 运行时引导（移植自 MJLua.m）+ 宿主符号适配 |
| `ScriptConfig` | 脚本目录解析与示例 init.lua 管理 |
| `ScriptConsoleWindowController` | 脚本控制台（日志流 + REPL） |
| `ScriptHelpWindowController` | 脚本帮助窗口（入门 / 模块 / API / Spoon，中英对照） |
| `SpoonsManagerCard` | 设置里内置 Spoon 的开关与触发参数表格 |
| `AppSettings` | UserDefaults 封装（ObservableObject） |

## 设计决策：为什么不发 Mac App Store

**App Store 强制 App Sandbox，而沙盒完全禁止 CGEventTap 事件监听**（即使授予辅助功能权限），
也无法安装特权助手 —— 两个核心能力都出不了沙盒。本项目仅提供 **DMG 直发完整版**
（Developer ID 签名 + 公证）。详见 [docs/DISTRIBUTION.md](docs/DISTRIBUTION.md)。

## 许可

MIT © 2026 MeiMacPlus。行为设计致谢 [SlowQuitApps](https://github.com/dteoh/SlowQuitApps)（GPL-2.0，本项目未复制其代码）。
内嵌组件的许可与升级流程见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。
