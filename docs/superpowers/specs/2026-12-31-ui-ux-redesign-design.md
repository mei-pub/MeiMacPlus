# MeiMacPlus UI/UX Redesign Specification

**Date:** 2026-12-31
**Branch:** `feature/ui-polish`
**Interactive Prototype:** `meimacplus-ui-design-draft.html` (approved by user)

## Intent & Why

MeiMacPlus now has a rich feature set (Hold-to-Quit, Keep Awake via virtual display, Mouse Smooth Scroll, embedded Hammerspoon Lua runtime + 89 bundled Spoons), but its UI grew incrementally around a fixed `1100×620` top-tab window stretched to accommodate a 4-column Spoons table. The result is sparse panes ("Keep Awake" has one toggle in a 1100px window), fragmented app behavior settings (Dock/Menu/Accessibility buried inside the Scripting tab), awkward shortcut editing (4 separate modifier checkboxes + raw text field), and a long 15-item plain `NSMenu` dropdown.

This redesign unifies MeiMacPlus into a cohesive, native macOS Sequoia/Sonoma-grade utility across all 6 visual surfaces without removing or breaking any existing capability.

## Goals, Non-Goals, Anti-Goals

- **Goals:**
  - Replace the fixed `1100×620` top-tab Settings window with a resizable `840×580` (`minSize: 760×500`) native macOS **Sidebar + Detail** layout with a `216px` translucent sidebar and `560px` max readable detail column.
  - Introduce an **Overview** dashboard (2×2 live status cards + unified App Behavior: launch at login, menu bar icon, dock icon) and pin the live **Accessibility status pill** at the bottom of the sidebar.
  - Promote **Spoons (89)** to its own dedicated sidebar section using a clean card-row list, search + filter pills (All / Enabled / Hotkey), and a **native click-to-record Hotkey Capsule** (`⌘⌥M`) instead of 4 modifier checkboxes + raw text field.
  - Upgrade the **Menu Bar** from a plain `NSMenu` to a `304px` **Control Center Popover** (`NSPopover` + SwiftUI) featuring 2×2 interactive module tiles, segmented ⌘Q delay selector, quick tool rows, and Settings/Quit footer (retaining right-click or standard accessibility fallbacks and preserving the amber "lit" status icon when Keep Awake is active).
  - Polish all **Auxiliary Surfaces** to share the same visual system:
    - **⌘Q Hold Overlay HUD**: tighter squircle glass card (`220×236`), smoother concentric ring, pill-badged app icon + name, green completion state.
    - **Permission Guide**: compact card-step layout with live polling indicator.
    - **Script Console**: refined dark log canvas, unified toolbar header (status dot, on-top toggle, reload, clear), crisp REPL bar.
    - **Scroll Monitor**: unified toolbar header with pause/resume + clear, tinted decision pill badges.
- **Non-Goals:**
  - No changes to underlying engine logic (`CmdQInterceptor`, `HoldEngine`, `KeepAwakeManager`, `ScrollEngine`, `LuaRuntime`, `AppSettings` storage keys).
  - No third-party UI dependencies; pure AppKit + SwiftUI targeting macOS 13.0+.
- **Anti-Goals:**
  - Losing any existing setting, `UserDefaults` key, or `hs.*` host hook (`openPreferencesWindow`, `menuBarIconVisible`, `consoleFloating`, etc.).
  - Breaking `Esc` window closing, `DroppedWindowRestore` on Keep Awake screen reconfiguration, or existing unit tests.

## Global Constraints

- **Deployment Target:** `MACOSX_DEPLOYMENT_TARGET = 13.0` (Ventura). Only use SwiftUI/AppKit APIs available on macOS 13.0+ (e.g., use 1-arg `onChange(of:) { newValue in }`, avoid macOS 14-only `@Observable` or `.contentMargins`).
- **Localization:** Every user-visible string MUST be localized in both `MeiMacPlus/Resources/zh-Hans.lproj/Localizable.strings` and `MeiMacPlus/Resources/en.lproj/Localizable.strings` via `L(...)`.
- **Window Lifecycle:** `SettingsWindowController`, `ScriptConsoleWindowController`, and `ScrollMonitorWindowController` must keep `isReleasedWhenClosed = false`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`, and `WindowEscapeCloser.attach(to:)` working across reopens.
- **Testing:** `scripts/test_dev.sh` must remain 100% green after every task.

## Approaches Considered

1. **Full SwiftUI + AppKit Hybrid Redesign (Selected):** Keep `NSWindowController` / `NSPanel` / `NSPopover` shells for reliable macOS window behavior (`collectionBehavior`, `Esc` closing, non-activating HUD, `DroppedWindowRestore`) while rebuilding all SwiftUI interiors with a shared design system (`UIDesignTokens.swift` + modular pane views). Trades slightly more AppKit glue for rock-solid macOS 13+ window stability.
2. **Pure SwiftUI `Settings` / `MenuBarExtra` Scene:** Cleaner SwiftUI code, but breaks `AppDelegate` single-instance/XCTest lifecycle, `DroppedWindowRestore`, custom amber template status icon rendering, and `hs.openPreferences()` hooks. Rejected.
3. **Incremental CSS-like Polish on Existing Top-Tab Window:** Keeps the 1100px window and 4-column Spoons table; fails to fix the root layout and interaction flaws. Rejected.

## Architecture & Surface Breakdown

1. **Shared Design System (`MeiMacPlus/Source/UI/DesignSystem.swift`)**:
   - Reusable SwiftUI primitives: `SurfaceCard`, `SettingRow`, `SectionHeader`, `StatusPill`, `CapabilityBadge`, `SegmentedPillPicker`, and `AppRuleListView` (shared by Hold-to-Quit whitelist/blacklist and Scroll blacklist).
2. **Hotkey Recorder (`MeiMacPlus/Source/UI/HotkeyRecorderView.swift`)**:
   - Pure helper `HotkeyFormatter` (converting `NSEvent` keyCode + modifiers to Hammerspoon `mods: [String]` + `key: String`, and formatting display symbols `⌘⌥M`).
   - Interactive capsule button: click to enter recording state (suppresses `WindowEscapeCloser`), press combo to save, `Esc` to cancel, `Delete`/`Backspace` to clear.
3. **Settings Window (`MeiMacPlus/Source/SettingsWindowController.swift` + `MeiMacPlus/Source/UI/SettingsPanes.swift`)**:
   - Resizable `840×580` (`minSize: 760×500`), `titlebarAppearsTransparent = true` / `.fullSizeContentView` with `216px` translucent sidebar (`NSVisualEffectView` / `.ultraThinMaterial`) and 6 sections:
     - `overview` (概览: 2×2 capability cards + unified App Behavior card)
     - `holdToQuit` (按住退出: master toggle, slider + quick markers, overlay toggle, segmented rule list)
     - `keepAwake` (保持清醒: master toggle, live hero status card, 2-column explanation cards)
     - `scroll` (鼠标滚动: master toggle, smooth toggle + 3 feel presets [跟手 200ms/1.0×, 均衡 300ms/1.0×, 丝滑 500ms/1.4×], duration & gain sliders, reverse toggles, monitor launcher, app blacklist)
     - `script` (Lua 脚本: master toggle, directory card with Reveal/Choose/Reset, Reload/Console/Help actions, console-on-top toggle, quick link to Spoons)
     - `spoons` (扩展 Spoons: dedicated full-height pane using redesigned `SpoonsManagerCard` with search, All/Enabled/Hotkey filter pills, card rows, and `HotkeyRecorderView`)
   - Bottom pinned Accessibility status pill in sidebar (shows live green/orange state + one-click "去授权" when untrusted).
4. **Menu Bar Control Center (`MeiMacPlus/Source/MenuBarController.swift` + `MeiMacPlus/Source/UI/MenuBarPopoverView.swift`)**:
   - Left-click opens `NSPopover` (`304px` wide, `.transient` behavior) hosting `MenuBarPopoverView`:
     - Header (M+ badge, live status line, Settings gear button)
     - 2×2 interactive module tiles (Quit Protection, Keep Awake, Smooth Scroll, Lua Script)
     - Segmented ⌘Q delay strip (`0.5s`, `1.0s`, `2.0s`, `3.0s`)
     - Quick Tools list (Script Console, Reload Scripts, Scroll Monitor, Script Help)
     - Permission warning banner if untrusted
     - Footer (Launch at Login toggle / Settings ⌘, / Quit)
   - Preserves `statusIcon(enabled:keepAwake:)` (with amber lit icon when Keep Awake is active), `isIconVisible`, `refresh()`, and all `AppDelegate` callbacks.
5. **Auxiliary Surfaces**:
   - `OverlayWindowController.swift`: compact `220×236` squircle glass HUD, refined progress ring (`strokeWidth: 7`, green completion transition), pill-badged app icon/name.
   - `PermissionGuideWindowController.swift`: modern header with app icon gradient badge, grouped 3-step card, live pulsing status indicator, primary CTA.
   - `ScriptConsoleWindowController.swift`: unified top toolbar (live green/gray status dot, on-top toggle, reload, clear), dark terminal canvas, clean bottom REPL bar.
   - `ScrollMonitorWindowController.swift`: unified top toolbar with Pause/Resume toggle + Clear, tinted capsule badges for decision states (`平滑`/`反转`/`发出`/`放行`).
