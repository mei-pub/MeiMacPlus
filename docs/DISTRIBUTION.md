# 分发与签名指南

## CI 自动发布（推荐路径）

`.github/workflows/release.yml`：推送 `v*` 标签即自动 测试 → Release 构建 →
签名与公证（配置了密钥时）→ DMG → 附到 GitHub Release。手动 dispatch 做的是
除「创建 Release」以外的全部步骤——**打标签前先拿它预演一遍**：

```bash
gh workflow run release.yml --ref main      # 预演：完整跑一遍，不发版
git tag vX.Y.Z && git push origin vX.Y.Z    # 预演通过后再正式发布
```

### 签名模式

- **没配密钥**：ad-hoc 签名，用户首次打开需右键 → 打开。
- **配齐下面 4 个 repo secrets**：Developer ID 签名 + 公证 + 装订（app 和 DMG 都做），
  用户拿到即可直接打开。
- **只配了一部分**：流水线在第一步就报错并列出缺哪几个——不会悄悄退回 ad-hoc。

与 MeiPic / MeiPDF 用的是**同名的 4 个 secret**；Team ID 从证书里读，不需要配。

| Secret | 内容 |
| --- | --- |
| `MACOS_CERTIFICATE_P12_BASE64` | **Developer ID Application** 证书的 `.p12`，base64 编码 |
| `MACOS_CERTIFICATE_PASSWORD` | 该 `.p12` 的导出密码 |
| `APPLE_ID` | 开发者 Apple ID 邮箱（公证用） |
| `APPLE_APP_PASSWORD` | 该 Apple ID 的 App 专用密码（公证用；account.apple.com → 登录与安全 → App 专用密码） |

### 配置步骤（一次性）

一条命令，按提示输入三样东西——`.p12` 的导出密码、Apple ID、App 专用密码：

```bash
scripts/set_ci_secrets.sh "/path/to/DeveloperID.p12"
```

脚本会先用密码打开 `.p12`，确认它确实是 `Developer ID Application`（不是就直接报错，
什么都不上传），再把 4 个 secret 经管道写进 GitHub——不落盘、不进命令行、不打印。
App 专用密码不是 Apple ID 的登录密码；之前给 MeiPic / MeiPDF 生成过的那个只要没吊销
就还能用。

也可以在仓库页 **Settings → Secrets and variables → Actions** 手动添加这 4 个；
证书的 base64 用 `/usr/bin/base64 -i /path/to/DeveloperID.p12 | pbcopy` 复制。

**关于证书**：必须是 `Developer ID Application`。`Apple Distribution`（Mac App Store 分发）
那一类证书不能给 DMG 签名。手动确认一张 `.p12` 是哪一种（会提示输入该文件的密码）：

```bash
/usr/bin/openssl pkcs12 -in "/path/to/cert.p12" -nokeys | /usr/bin/openssl x509 -noout -subject
# 要看到 CN=Developer ID Application: …；若是 CN=Apple Distribution: … 就用错了
```

路径要写全（`/usr/bin/openssl`）：Homebrew 的 OpenSSL 默认不带 RC2 旧算法，读不了
钥匙串导出的 `.p12`，只会报 `Could not find or decode certificate from <stdin>`
（非要用它得加 `-legacy`）。也不要用 `2>/dev/null` 吞掉报错——密码不对时 `pkcs12`
会在 stderr 提示 `Mac verify error: invalid password?`。

证书只在钥匙串里、没有 `.p12` 文件时：「钥匙串访问」→ 我的证书 →
选中 `Developer ID Application: …` 这**一张** → 导出为 `.p12`（设一个导出密码）。
不要对整个登录钥匙串用 `security export -t identities`：那会把其中的**全部**私钥
（连 App Store 证书的也算上）打进同一个文件。

### 预演

配好后先 `gh workflow run release.yml --ref main`（不发版），日志里应依次出现
`Signing secrets found` → `signed: … Mach-O files, none ad-hoc` → `Accepted submission` →
`accepted source=Notarized Developer ID`。此后打的每个标签都是正式签名的包。

### 当前状态（2026-12-05）

- GitHub **已配置**这 4 个 secrets，预演已产出 Developer ID 签名 + 公证的 DMG：97 个 Mach-O
  文件全部由 Developer ID Application 签名、无一 ad-hoc，app 与 DMG 的 Gatekeeper 判定均为
  `accepted source=Notarized Developer ID`。
- v1.5.0 / v1.5.1 是在这之前发的，仍是 ad-hoc 签名；从下一个标签起为正式签名。
- 签名证书 `Developer ID Application: Income Mei (8KV7MAV54M)` **有效期至 2027-02-01**：到期前需在
  开发者后台重新签发，导出新的 `.p12` 后更新 `MACOS_CERTIFICATE_P12_BASE64`（及密码 secret）。
- 本地备选路径用的公证凭据 profile `notary-meimacplus` 不在本机钥匙串里；走本地流程前需重新
  `store-credentials`（Apple ID + App 专用密码即可，见下方第 2 步）。

## 本地签名与公证（备选路径）

日常发版走上面的 CI 即可；需要在本机产出正式签名的包时用这条路径。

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

# 公证凭据：Apple ID + App 专用密码（与 CI 同一套；account.apple.com → 登录与安全 → App 专用密码）
export NOTARY_PROFILE="notary-meimacplus"   # xcrun notarytool store 的 profile 名
xcrun notarytool store-credentials "$NOTARY_PROFILE" \
  --apple-id you@example.com --team-id "$SIGN_TEAM" --password xxxx-xxxx-xxxx-xxxx

./scripts/sign_and_notarize.sh
```

脚本做的事：Release 构建 → Developer ID 签名 → `notarytool submit` 公证 →
`stapler` 装订 → 打 DMG → 签名 DMG。产物在 `dist/`。

**嵌套代码的签名**：包里有近百个 Mach-O 文件（92 个 vendored hs.* dylib、LuaSkin、
MeiHSRuntime.dylib、hs 命令行工具、特权助手 `Contents/Library/LaunchDaemons/MeiMacPlusHelper`）。
`scripts/codesign_app.sh`（CI 与本地共用）由内向外逐个显式签名，最后校验「无一 ad-hoc」。
**不要用 `codesign --deep`**：实测它会签 dylib 和 framework，却漏掉 `LaunchDaemons/`
下的特权助手（保持 ad-hoc，公证必被拒），还会把 Xcode 留在嵌套代码上的调试权限
`get-task-allow` 原样保留。助手的 XPC 客户端校验基于"签名有效 + 指定标识符"，
Developer ID 与本机信任的自签名开发证书都能通过。

（另一种：App Store Connect API 密钥——appstoreconnect.apple.com → Users and Access →
Integrations → Team Keys——`xcrun notarytool store-credentials meimacplus --key AuthKey_KEYID.p8
--key-id KEYID --issuer ISSUER`。）

### 3. 分发校验

```bash
spctl -a -t open --context context:primary-signature -vv dist/MeiMacPlus-x.y.z.dmg   # accepted source=Notarized Developer ID
xcrun stapler validate dist/MeiMacPlus-x.y.z.dmg
shasum -a 256 -c dist/MeiMacPlus-x.y.z.dmg.sha256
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
