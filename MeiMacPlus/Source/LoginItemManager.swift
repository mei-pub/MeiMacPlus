import Foundation
import os
import ServiceManagement

/// Launch-at-login via `SMAppService` (macOS 13+), with a user LaunchAgent
/// fallback when macOS's Background Task Management database rejects
/// `SMAppService.mainApp` (for example, `errSecCSReqFailed -67050` after
/// switching signing identities between a local Dev build and Developer ID).
enum LoginItemManager {

    private static let log = Logger(subsystem: "com.meimacplus.MeiMacPlus", category: "loginItem")

    private static let fallbackLabel = "com.meimacplus.MeiMacPlus.login"

    private static var fallbackPlistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(fallbackLabel).plist")
    }

    private static var hasFallbackAgent: Bool {
        FileManager.default.fileExists(atPath: fallbackPlistURL.path)
    }

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled || hasFallbackAgent
    }

    /// - Returns: `false` if neither `SMAppService` nor the fallback LaunchAgent
    ///   could be updated to match `enabled`.
    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        if enabled {
            // 1. Prefer native SMAppService.
            do {
                try SMAppService.mainApp.register()
            } catch {
                log.notice("SMAppService register threw: \(error.localizedDescription, privacy: .public)")
            }
            if SMAppService.mainApp.status == .enabled {
                removeFallbackAgent()
                return true
            }

            // 2. Retry once after unregistering (can clear a stale BTM entry).
            try? SMAppService.mainApp.unregister()
            try? SMAppService.mainApp.register()
            if SMAppService.mainApp.status == .enabled {
                removeFallbackAgent()
                return true
            }

            // 3. Fallback: standard per-user LaunchAgent that opens this app at login.
            log.notice("SMAppService status=\(String(describing: SMAppService.mainApp.status), privacy: .public) — installing LaunchAgent fallback")
            return installFallbackAgent()
        } else {
            removeFallbackAgent()
            do {
                try SMAppService.mainApp.unregister()
            } catch {
                log.notice("SMAppService unregister threw: \(error.localizedDescription, privacy: .public)")
            }
            return !isEnabled
        }
    }

    private static func installFallbackAgent() -> Bool {
        let appPath = Bundle.main.bundleURL.path
        let plist: [String: Any] = [
            "Label": fallbackLabel,
            "ProgramArguments": ["/usr/bin/open", "-a", appPath],
            "RunAtLoad": true,
            "LimitLoadToSessionType": "Aqua",
        ]
        do {
            let dir = fallbackPlistURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: fallbackPlistURL, options: .atomic)
            return true
        } catch {
            log.error("LaunchAgent fallback write failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private static func removeFallbackAgent() {
        try? FileManager.default.removeItem(at: fallbackPlistURL)
    }
}
