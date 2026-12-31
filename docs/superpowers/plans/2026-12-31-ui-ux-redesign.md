# MeiMacPlus UI/UX Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild MeiMacPlus's entire UI (Settings sidebar window, Spoons manager with click-to-record hotkey capsules, Control Center menu bar popover, Hold-to-Quit HUD, and auxiliary tool windows) into a cohesive macOS 13+ native design without losing any capability or breaking existing tests.

**Architecture:** Keep the AppKit window/panel/popover controllers for reliable macOS window lifecycle (`collectionBehavior`, `Esc` closing, `DroppedWindowRestore`, non-activating HUD) while introducing a shared SwiftUI design system (`MeiMacPlus/Source/UI/`) and rebuilding each visual surface modularly. Because `MeiMacPlus.xcodeproj` uses `PBXFileSystemSynchronizedRootGroup`, new `.swift` files under `MeiMacPlus/Source/` and `MeiMacPlusTests/` are automatically compiled without editing `project.pbxproj`.

**Tech Stack:** Swift 5, AppKit, SwiftUI (macOS 13.0+ Ventura deployment target), XCTest (`scripts/test_dev.sh`).

**Spec:** `docs/superpowers/specs/2026-12-31-ui-ux-redesign-design.md`

## Global Constraints

- `MACOSX_DEPLOYMENT_TARGET = 13.0`: only use SwiftUI/AppKit APIs available on macOS 13.0+ (use 1-arg `onChange(of:) { newValue in }`, `ObservableObject`/`@ObservedObject`, avoid macOS 14-only APIs).
- Every user-visible string MUST exist in both `MeiMacPlus/Resources/zh-Hans.lproj/Localizable.strings` and `MeiMacPlus/Resources/en.lproj/Localizable.strings` and be accessed via `L(...)`.
- Preserve all `AppSettings` `UserDefaults` keys, `AppDelegate` callbacks, and `hs.*` host hooks (`openPreferencesWindow`, `closePreferencesWindow`, `menuBarIconVisible`, `consoleFloating`).
- Preserve `isReleasedWhenClosed = false`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`, and `WindowEscapeCloser` behavior on all persistent windows.
- Run `scripts/test_dev.sh` and verify 100% pass before committing each task.

## Review Focus

- **Esc during Hotkey Recording:** Pressing `Esc` while recording a Spoon hotkey inside Settings must cancel recording and keep the Settings window open (must NOT trigger `WindowEscapeCloser` to close the window). Covered in Task 2.
- **Hotkey Normalization for Hammerspoon:** `NSEvent` key presses with modifiers (e.g., `⌘⌥M`, `⌃⇧Space`, `F5`) must map to valid Hammerspoon modifier names (`["cmd", "alt", "ctrl", "shift"]`) and lowercase key strings; bare modifier presses or modifier-less letter keys must be rejected cleanly. Covered in Task 2.
- **Menu Bar Icon & Popover Safety:** Toggling Keep Awake from either Settings or the Popover must update the menu bar icon (amber lit vs template monochrome); hiding the menu bar icon while Dock icon is off must remain disabled so the user cannot lock themselves out. Covered in Task 4 & Task 5.
- **Accessibility Untrusted State:** When `CmdQInterceptor.isProcessTrusted()` is false, Quit Protection and Smooth Scroll controls in both Settings and Menu Bar Popover must show disabled/untrusted state and provide a direct "Grant Permission" action. Covered in Task 4 & Task 5.
- **Window Lifecycle & Reopen Stability:** Reopening Settings, Script Console, and Scroll Monitor after closing via `Esc` or close button must preserve `Esc` closing, refresh timers, and `DroppedWindowRestore` semantics. Covered in Task 4 & Task 6.

---

### Task 1: Shared Design System & Bilingual Localization Keys

**Files:**
- Create: `MeiMacPlus/Source/UI/DesignSystem.swift`
- Modify: `MeiMacPlus/Resources/zh-Hans.lproj/Localizable.strings`
- Modify: `MeiMacPlus/Resources/en.lproj/Localizable.strings`

**Interfaces:**
- Produces in `DesignSystem.swift`:
  - `enum UIMetrics` (`sidebarWidth: CGFloat = 216`, `detailMaxWidth: CGFloat = 560`, `cardCornerRadius: CGFloat = 11`, `windowDefaultSize = NSSize(width: 840, height: 580)`, `windowMinSize = NSSize(width: 760, height: 500)`)
  - `struct SurfaceCard<Content: View>: View`
  - `struct SettingRow<Control: View>: View` (title, optional subtitle, trailing control, optional top divider)
  - `struct SectionHeader: View` (title, optional subtitle, optional trailing view)
  - `struct StatusPill: View` (text, color, optional pulsing dot)
  - `struct CapabilityIconBadge: View` (systemName, tint, size)
  - `struct AppRuleListView: View` (items binding, emptyText, addRunningLabel, pickLabel, manualPlaceholder, addLabel)

- [ ] **Step 1: Add all new localization keys to both `zh-Hans.lproj/Localizable.strings` and `en.lproj/Localizable.strings`**
  Add keys for: overview section/subtitle/quick links, sidebar group headers (`settings.sidebar.core`, `settings.sidebar.automation`, `settings.section.overview`, `settings.section.spoons`), app behavior labels, hold-to-quit rule mode pills (`settings.whitelist.mode.exclude`, `settings.whitelist.mode.onlyProtect`), keep-awake hero status & structured info cards, scroll feel presets (`settings.scroll.preset.snappy`, `balanced`, `silky`), hotkey recorder states (`hotkey.record`, `hotkey.recording`, `hotkey.clear`), Spoons filters (`settings.spoons.filter.all`, `enabled`, `hotkey`), popover status & actions, scroll monitor pause/resume.

- [ ] **Step 2: Create `MeiMacPlus/Source/UI/DesignSystem.swift`**
  Implement `UIMetrics`, `SurfaceCard`, `SettingRow`, `SectionHeader`, `StatusPill`, `CapabilityIconBadge`, and `AppRuleListView` using macOS 13+ SwiftUI semantic colors (`.windowBackgroundColor`, `.controlBackgroundColor`, `.separatorColor`, `.primary`, `.secondary`).

- [ ] **Step 3: Build & run tests to verify compilation**
  Run: `scripts/test_dev.sh`
  Expected: Build succeeds and all existing tests pass.

- [ ] **Step 4: Commit**
  `git add MeiMacPlus/Source/UI/DesignSystem.swift MeiMacPlus/Resources/ && git commit -m "ui: add shared design system primitives and bilingual copy"`

---

### Task 2: Hotkey Formatter, Click-to-Record Capsule & WindowEscapeCloser Guard

**Files:**
- Modify: `MeiMacPlus/Source/WindowEscapeCloser.swift`
- Create: `MeiMacPlus/Source/UI/HotkeyRecorderView.swift`
- Create: `MeiMacPlusTests/HotkeyFormatterTests.swift`
- Modify: `MeiMacPlusTests/WindowLifecycleTests.swift`

**Interfaces:**
- Produces in `WindowEscapeCloser.swift`:
  - `static var isSuppressed: Bool` (when `true`, `shouldClose(_:in:)` returns `false`)
- Produces in `HotkeyRecorderView.swift`:
  - `enum HotkeyFormatter`:
    - `static func canonicalMods(from flags: NSEvent.ModifierFlags) -> [String]` (returns subset of `["cmd", "alt", "ctrl", "shift"]` in that order)
    - `static func keyName(from keyCode: UInt16, charactersIgnoringModifiers: String?) -> String?` (handles letters, digits, space, return, tab, arrows, F1–F12)
    - `static func displayString(mods: [String], key: String) -> String` (e.g. `"⌘ ⌥ M"`, or `""` if key is empty)
    - `static func isValidCombo(mods: [String], key: String) -> Bool` (requires non-empty key AND either non-empty mods or function key F1–F12)
  - `struct HotkeyRecorderView: View` (takes `mods: Binding<[String]>`, `key: Binding<String>`)

- [ ] **Step 1: Write failing unit tests in `MeiMacPlusTests/HotkeyFormatterTests.swift` and `MeiMacPlusTests/WindowLifecycleTests.swift`**
  Test `canonicalMods`, `keyName` (letters, space, F-keys), `displayString`, `isValidCombo` (rejects bare `"a"`, accepts `["cmd", "alt"] + "m"`, accepts `[] + "f5"`), and `WindowEscapeCloser.isSuppressed = true` preventing `Esc` from closing a window.

- [ ] **Step 2: Run tests to verify they fail**
  Run: `scripts/test_dev.sh`
  Expected: Compilation failure (`HotkeyFormatter` / `isSuppressed` not defined).

- [ ] **Step 3: Implement `WindowEscapeCloser.isSuppressed` and `MeiMacPlus/Source/UI/HotkeyRecorderView.swift`**
  - Add `static var isSuppressed = false` check at top of `WindowEscapeCloser.shouldClose(_:in:)`.
  - Implement `HotkeyFormatter` and `HotkeyRecorderView` using a local `NSEvent` `.keyDown` monitor active only while `isRecording == true` (setting `WindowEscapeCloser.isSuppressed = true` while recording, always restoring `false` on commit/cancel/`onDisappear`). `Esc` cancels; `Delete`/`Backspace` (keyCode 51/117) clears; valid combo saves and exits recording.

- [ ] **Step 4: Run tests to verify they pass**
  Run: `scripts/test_dev.sh`
  Expected: All tests pass including `HotkeyFormatterTests` and new `WindowLifecycleTests` case.

- [ ] **Step 5: Commit**
  `git add MeiMacPlus/Source/WindowEscapeCloser.swift MeiMacPlus/Source/UI/HotkeyRecorderView.swift MeiMacPlusTests/ && git commit -m "ui: add hotkey formatter and click-to-record capsule with Esc guard"`

---

### Task 3: Redesigned Spoons Manager (Card List + Filter Pills + Hotkey Capsule)

**Files:**
- Modify: `MeiMacPlus/Source/Scripting/SpoonsManagerCard.swift`

**Interfaces:**
- Consumes: `HotkeyRecorderView`, `SurfaceCard`, `SectionHeader`, `AppSettings.shared`, `SpoonCatalog.all`, `SpoonUsageStore`
- Produces:
  - `enum SpoonFilterMode: String, CaseIterable, Identifiable` (`all`, `enabled`, `hotkey`)
  - `struct SpoonsManagerCard: View` (full-height searchable, filterable card-row list for the dedicated Spoons sidebar pane)

- [ ] **Step 1: Rebuild `SpoonsManagerCard.swift`**
  - Replace the 4-column fixed-height `Table` and 4 modifier checkboxes + text field with:
    - Top header showing title, subtitle, and `已启用 X / Y` pill badge.
    - Search input + `SpoonFilterMode` filter pills (`全部` / `已启用` / `快捷键类`).
    - Scrollable `LazyVStack` inside a `SurfaceCard` (separated by subtle dividers) where each row displays:
      - Left: monospace Spoon name + active green dot when enabled + localized usage description (and trigger hint if any).
      - Right: trigger control (`HotkeyRecorderView` for hotkey-capable spoons, compact stepper for interval spoons, subtle badge for auto / init.lua config spoons) + macOS `.switch` toggle.
    - Empty search state when no spoons match.

- [ ] **Step 2: Build & run tests**
  Run: `scripts/test_dev.sh`
  Expected: PASS.

- [ ] **Step 3: Commit**
  `git add MeiMacPlus/Source/Scripting/SpoonsManagerCard.swift && git commit -m "ui: redesign Spoons manager with card rows, filters, and hotkey capsules"`

---

### Task 4: Sidebar Settings Window & All 6 Settings Panes

**Files:**
- Create: `MeiMacPlus/Source/UI/SettingsPanes.swift`
- Modify: `MeiMacPlus/Source/SettingsWindowController.swift`

**Interfaces:**
- Consumes: `DesignSystem.swift`, `SpoonsManagerCard`, `AppSettings.shared`, `LoginItemManager`, `CmdQInterceptor.isProcessTrusted()`, `AppDelegate` actions
- Produces:
  - `enum SettingsSection: String, CaseIterable, Identifiable` (`overview`, `holdToQuit`, `keepAwake`, `scroll`, `script`, `spoons`)
  - `SettingsWindowController`: `present(section: SettingsSection? = nil)` (with default `present()` preserved for existing callers)

- [ ] **Step 1: Create `MeiMacPlus/Source/UI/SettingsPanes.swift`**
  Implement all 6 panes constrained to `UIMetrics.detailMaxWidth` (except Spoons which can use full available detail width up to 680pt):
  - `OverviewSettingsPane`: 2×2 interactive capability cards (Hold to Quit, Keep Awake, Mouse Scroll, Lua Script) with live status summaries and click-to-navigate links + unified **App Behavior** `SurfaceCard` (Launch at Login, Show Menu Bar Icon with Dock guard, Show Dock Icon).
  - `HoldToQuitSettingsPane`: header with master toggle, hold duration slider (0.2s–5.0s with marker ticks & live readout) + overlay toggle, and segmented `排除名单` / `仅保护名单` `AppRuleListView`.
  - `KeepAwakeSettingsPane`: header with master toggle, live hero status card (amber sun when on, moon when off), and 2-column explanation cards (Virtual Display mechanism + Usage Notes).
  - `ScrollSettingsPane`: header with master toggle, smooth scroll card with 3 feel preset pills (`跟手` 200ms/1.0×, `均衡` 300ms/1.0×, `丝滑` 500ms/1.4×), duration/gain sliders, vertical/horizontal reverse toggles, Scroll Monitor launcher card, and excluded apps `AppRuleListView`.
  - `ScriptSettingsPane`: header with master toggle, script directory card (status pill, monospace path, Reveal / Choose / Reset, Reload / Console / Help buttons), console-on-top toggle, and quick bridge card to Spoons pane.
  - `SpoonsSettingsPane`: wraps `SpoonsManagerCard()` with clean padding.

- [ ] **Step 2: Rebuild `MeiMacPlus/Source/SettingsWindowController.swift`**
  - Window size `840×580`, resizable (`[.titled, .closable, .miniaturizable, .resizable]`), `minSize: 760×500`, `titlebarAppearsTransparent = true`, `.fullSizeContentView`.
  - Layout: `HStack(spacing: 0)` with `216px` translucent sidebar (grouped navigation: Overview, Core Features with live status dots, Automation with enabled Spoons badge, plus pinned bottom Accessibility status pill with live check + "Grant" action) and scrollable detail canvas.
  - Keep `isReleasedWhenClosed = false`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`, and `WindowEscapeCloser.attach(to: window)`.

- [ ] **Step 3: Build & run tests**
  Run: `scripts/test_dev.sh`
  Expected: All tests pass, including `testSettingsWindowClosesOnEscape`.

- [ ] **Step 4: Commit**
  `git add MeiMacPlus/Source/SettingsWindowController.swift MeiMacPlus/Source/UI/SettingsPanes.swift && git commit -m "ui: rebuild Settings window with macOS sidebar architecture and 6 panes"`

---

### Task 5: Menu Bar Control Center Popover

**Files:**
- Create: `MeiMacPlus/Source/UI/MenuBarPopoverView.swift`
- Modify: `MeiMacPlus/Source/MenuBarController.swift`

**Interfaces:**
- Consumes: `AppSettings.shared`, `LoginItemManager`, `CmdQInterceptor.isProcessTrusted()`, `DesignSystem.swift`
- Produces:
  - `MenuBarController` keeps all existing public properties and callbacks (`onToggleEnabled`, `onSetDelay`, `onOpenSettings`, `onToggleLoginItem`, `onToggleKeepAwake`, `onToggleScroll`, `onOpenScrollMonitor`, `onToggleScript`, `onOpenScriptConsole`, `onReloadScripts`, `onOpenScriptHelp`, `onOpenAbout`, `onQuit`, `isIconVisible`, `setIconVisible(_:)`, `refresh()`, `statusIcon(enabled:keepAwake:)`).

- [ ] **Step 1: Create `MeiMacPlus/Source/UI/MenuBarPopoverView.swift`**
  Implement `304px` Control Center SwiftUI view:
  - Header: M+ badge, title, live status line (green dot when ready, orange warning when Accessibility untrusted), Settings gear button.
  - Untrusted banner (only when `!trusted`) with one-click "Grant Accessibility Permission".
  - 2×2 interactive module tiles (`退出保护`, `保持清醒`, `平滑滚动`, `Lua 脚本`) with tinted active backgrounds, icons, and live status labels.
  - Segmented ⌘Q hold delay picker (`0.5s`, `1.0s`, `2.0s`, `3.0s`).
  - Compact tools card (`脚本控制台`, `重新加载脚本`, `滚动监视器`, `脚本帮助`) respecting enabled states.
  - Footer bar (`开机自启` toggle / `设置 ⌘,` / `关于` / `退出`).

- [ ] **Step 2: Update `MeiMacPlus/Source/MenuBarController.swift` to host `NSPopover`**
  - Replace `item.menu = menu` with status item button click handler that toggles a `.transient` `NSPopover` (`animates = true`) hosting `MenuBarPopoverView`.
  - Refresh accessibility trust state each time the popover opens; dismiss the popover automatically before opening windows (Settings, Console, Scroll Monitor, Help, Permission Guide, About).
  - Keep `statusIcon(enabled:keepAwake:)` intact (amber lit state when Keep Awake is active).

- [ ] **Step 3: Build & run tests**
  Run: `scripts/test_dev.sh`
  Expected: All tests pass.

- [ ] **Step 4: Commit**
  `git add MeiMacPlus/Source/MenuBarController.swift MeiMacPlus/Source/UI/MenuBarPopoverView.swift && git commit -m "ui: upgrade menu bar to Control Center popover"`

---

### Task 6: Polish ⌘Q Overlay HUD & Auxiliary Windows (Permission Guide, Script Console, Scroll Monitor)

**Files:**
- Modify: `MeiMacPlus/Source/OverlayWindowController.swift`
- Modify: `MeiMacPlus/Source/PermissionGuideWindowController.swift`
- Modify: `MeiMacPlus/Source/Scripting/ScriptConsoleWindowController.swift`
- Modify: `MeiMacPlus/Source/ScrollMonitorWindowController.swift`

**Interfaces:**
- Preserves all existing public APIs (`OverlayWindowController.show/update/complete/hide`, `PermissionGuideWindowController.present/onPermissionGranted`, `ScriptConsoleWindowController.present/startRefreshing/stopRefreshing/isRefreshing`, `ScrollMonitorWindowController.present/startRefreshing/stopRefreshing/isRefreshing`).

- [ ] **Step 1: Refine `OverlayWindowController.swift`**
  - Tighter `220×236` squircle glass panel (`cornerRadius: 28`), `108×108` progress ring (`lineWidth: 7`) transitioning to green checkmark on completion, pill-badged target app icon + name, crisp monospaced countdown.

- [ ] **Step 2: Refine `PermissionGuideWindowController.swift`**
  - Modern header with gradient app badge + title + privacy note, grouped 3-step `SurfaceCard`, live pulsing status indicator ("Listening for permission…"), secondary Recheck + prominent primary Open System Settings buttons.

- [ ] **Step 3: Refine `ScriptConsoleWindowController.swift`**
  - Unified toolbar header with live status dot, `置顶` toggle button (bound to `AppSettings.shared.consoleOnTop`), `重载` button, and `清空` button; refined dark console log canvas; clean bottom REPL prompt bar with prominent Run button.

- [ ] **Step 4: Refine `ScrollMonitorWindowController.swift`**
  - Unified toolbar header with live badge, `暂停/继续` toggle (freezes display without stopping engine), and `清空` button; tinted capsule pills for decision column (`平滑`, `反转`, `发出`, `放行`).

- [ ] **Step 5: Build & run full test suite**
  Run: `scripts/test_dev.sh`
  Expected: All unit & lifecycle tests pass (`WindowLifecycleTests`, `HotkeyFormatterTests`, `LuaRuntimeTests`, `AppSettingsTests`, etc.).

- [ ] **Step 6: Commit**
  `git add MeiMacPlus/Source/OverlayWindowController.swift MeiMacPlus/Source/PermissionGuideWindowController.swift MeiMacPlus/Source/Scripting/ScriptConsoleWindowController.swift MeiMacPlus/Source/ScrollMonitorWindowController.swift && git commit -m "ui: unify ⌘Q HUD, Permission Guide, Script Console, and Scroll Monitor"`

---

### Task 7: Full Build Verification & Visual Smoke Check

**Files:**
- None (verification only)

- [ ] **Step 1: Run full test suite (`scripts/test_dev.sh`)**
  Expected: 0 failures.

- [ ] **Step 2: Run full dev app build (`scripts/build_dev.sh` or `xcodebuild build`)**
  Expected: Clean build with zero Swift compiler warnings in new/modified UI files.

- [ ] **Step 3: Verify git status & commit spec/plan docs if not yet committed**
  Run: `git status && git log --oneline -n 10`
