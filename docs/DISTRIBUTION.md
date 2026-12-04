# 分发与签名指南

## CI 自动发布（推荐路径）

`.github/workflows/release.yml`：推送 `v*` 标签即自动 测试 → Release 构建 →
DMG → 附到 GitHub Release；手动 dispatch 只构建并上传 artifact。

```bash
git tag v1.1.0 && git push origin v1.1.0
```

**签名模式**：
- 无密钥（默认）：ad-hoc 签名，用户首次打开需 右键 → 打开。
- 配置以下 5 个 repo secrets 后自动升级为 Developer ID 签名 + 公证 + 装订：

| Secret | 内容 |
| --- | --- |
| `MACOS_CERTIFICATE` | Developer ID Application `.p12` 的 base64（`base64 -i cert.p12 \| pbcopy`） |
| `MACOS_CERTIFICATE_PWD` | 该 .p12 的密码 |
| `APPLE_NOTARY_KEY` | App Store Connect API key `.p8` 的 base64 |
| `APPLE_NOTARY_KEY_ID` | Key ID |
| `APPLE_NOTARY_ISSUER_ID` | Issuer ID |

## 本地手动分发（备选）

### 当前状态

- DMG 内的 `MeiMacPlus.app` 为 **ad-hoc 签名**（Hardened Runtime 已开启）。
  本机自用没问题；分发给其他用户时 Gatekeeper 会拦截，需要用户右键打开或在
  系统设置中放行。
- 本机钥匙串当前**没有 Developer ID 证书**。正式分发按下面步骤补齐即可，
  应用代码无需任何改动。

## 正式分发（Developer ID + 公证）

### 1. 创建证书（一次性）

1. 在 https://developer.apple.com/account → Certificates → "+" 创建：
   - `Developer ID Application` 证书（签名用）
   - `Apple Worldwide Developer Relations (WWDR)` 中间证书一般会自动获得
2. Xcode → Settings → Accounts → 你的团队 → Manage Certificates → 导入，
   或直接双击 `.p12` 导入登录钥匙串。
3. 验证：`security find-identity -v -p codesigning` 应出现
   `"Developer ID Application: YOUR NAME (TEAMID)"`。

### 2. 签名 + 公证 + 打 DMG

```bash
export SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAMID)"
export SIGN_TEAM="TEAMID"

# 方式 A：公证凭据用 App Store Connect API Key（推荐，CI 友好）
#   在 appstoreconnect.apple.com → Users and Access → Integrations → Team Keys 创建
export NOTARY_PROFILE="notary-meimacplus"   # xcrun notarytool store 的 profile 名
#   注：MeiQuitManage 时代的 profile 名为 notary-meiquit；改名后首次发布需
#   重新 store-credentials，或临时用 NOTARY_PROFILE=notary-meiquit 覆盖。
xcrun notarytool store-credentials "$NOTARY_PROFILE" \
  --key AuthKey_XXXXXXXXXX.p8 --key-id KEYID --issuer ISSUER

./scripts/sign_and_notarize.sh
```

脚本做的事：Release 构建 → Developer ID 签名 → `notarytool submit` 公证 →
`stapler` 装订 → 打 DMG → 签名 DMG。产物在 `dist/`。

**特权助手（MeiMacPlusHelper）签名注意**：包内嵌
`Contents/Library/LaunchDaemons/MeiMacPlusHelper`，公证要求所有嵌套代码同签。
脚本用 `codesign --deep` 会一并处理（嵌套先签、外层后签）。若手工签名，务必
先签 helper 再签 .app，顺序不能反。助手的 XPC 客户端校验基于"签名有效 +
指定标识符"，Developer ID 与本机信任的自签名开发证书都能通过。

（方式 B：用 Apple ID 双因子公证：`xcrun notarytool store-credentials
meimacplus --apple-id you@example.com --team-id TEAMID --password app-specific-password`）

### 3. 分发校验

```bash
spctl -a -t exec --verbose=4 dist/MeiMacPlus-1.0.0.dmg/MeiMacPlus.app  # 应显示 accepted
xcrun notarytool history --keychain-profile notary-meimacplus
```

## 为什么没有 Mac App Store 版本（决策记录）

- App Store 强制 **App Sandbox**；沙盒环境下 `CGEvent.tapCreate` 无法创建
  （即使授予辅助功能权限也不行），而事件监听是“按住 ⌘Q”体验的核心。
- 用户已确认：本项目只做 **DMG 完整版**，放弃 MAS 上架。

若将来要恢复上架，技术路径（保留在本仓库的扩展点）：

1. `InterceptPolicy`/`HoldEngine` 均为纯逻辑，可直接复用；
2. 新增 "MeiMacPlusLite" 沙盒 target：用 Carbon `RegisterEventHotKey`
   注册 ⌘Q 热键（沙盒允许），按住检测依赖按键 auto-repeat 信号推断；
3. 退出动作改用 Apple Event + `NSAppleEventsUsageDescription`（带用户授权弹窗）；
4. 该版本无法 100% 复刻 keyUp 精确检测，体验有损 —— 这正是当初放弃的原因。

## Hammerspoon 运行时 vendoring（1.5.0 起）

脚本功能内嵌 Hammerspoon 官方运行时，来源与流程：

- `scripts/fetch_hs_runtime.sh`：下载 **pin 版本**（1.1.1）的官方 release zip，
  **sha256 校验**，抽取 `LuaSkin.framework`、全部 92 个 `hs/*.dylib`（不裁剪）、
  `extensions/`、`setup.lua`、`docs.json`、`HSChooserWindow.nib` 等到
  `build/hs-vendor/`；同时按上游 Podfile.lock 的版本拉取网络/硬件模块所依赖的
  第三方库源码（CocoaAsyncSocket、SocketRocket、CocoaHTTPServer fork、
  CocoaLumberjack、MIKMIDI、ORSSerialPort、ASCIImage）与官方 Spoon 库（89 个，
  下载地址固定到上游 commit——分支压缩包会漂移），并把 `HSuicore.h/.m` 源码写入 `MeiMacPlus/Source/Scripting/Vendor/`
  （随 git 提交）。
- Xcode 的 "Vendor HS Runtime" Run Script phase 把产物拷进 app bundle，用
  `xcrun clang -dynamiclib` 把第三方库源码 + HSuicore + MJ stubs 编成
  `MeiHSRuntime.dylib`（hs.* dylib 绑定的宿主符号由它导出），生成脚本帮助数据
  （`assemble_help_data.py`），并对 vendored 产物逐个 ad-hoc 重签（启用
  `alwaysOutOfDate`，因为输入不在 Xcode 依赖图内；最终签名由其后的 codesign 步骤完成）。
- 主 target 以 `OTHER_LDFLAGS = -framework LuaSkin` 链接；加载 vendored
  dylib 需要 `MeiMacPlus.entitlements` 里的
  `com.apple.security.cs.disable-library-validation`。
- **重签必须带 `--entitlements`**（build_dev.sh / sign_and_notarize.sh /
  CI 均已配置）：丢失 entitlements 会同时破坏 TCC 身份稳定性与 dylib 加载。
- **升级流程**：改 `HS_VERSION`/`HS_SHA256`（上游 Podfile.lock 变了还要改第三方库
  pin）→ 删 `build/hs-vendor` → 重跑脚本 → 全量测试（`testAllVendoredModulesLoad` 是
  宿主符号与模块完整性的回归门）。docs 或 Spoon 集合有变时重跑
  `scripts/translate_help.py` 刷新 `scripts/help_zh.json`（翻译结果随仓库提交，
  CI 不做翻译；缺失时构建直接失败），并按新 init.lua 核对 `scripts/spoon_usage_zh.json`。
  详见 [THIRD_PARTY_LICENSES.md](../THIRD_PARTY_LICENSES.md)。

## 关键命令速查

```bash
# 构建
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project MeiMacPlus.xcodeproj -scheme MeiMacPlus \
  -configuration Release -derivedDataPath build/DerivedData build

# 测试
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project MeiMacPlus.xcodeproj -scheme MeiMacPlus \
  -configuration Debug -derivedDataPath build/DerivedData test

# 打 DMG（不签名，快速验证）
./scripts/make_dmg.sh
```
