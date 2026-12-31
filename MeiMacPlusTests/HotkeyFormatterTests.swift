import AppKit
import XCTest
@testable import MeiMacPlus

final class HotkeyFormatterTests: XCTestCase {

    func testCanonicalModsOrdering() {
        let flags: NSEvent.ModifierFlags = [.shift, .command, .control, .option, .capsLock]
        XCTAssertEqual(HotkeyFormatter.canonicalMods(from: flags), ["cmd", "alt", "ctrl", "shift"])
    }

    func testKeyNameMapping() {
        XCTAssertEqual(HotkeyFormatter.keyName(from: 46, charactersIgnoringModifiers: "M"), "m")
        XCTAssertEqual(HotkeyFormatter.keyName(from: 49, charactersIgnoringModifiers: " "), "space")
        XCTAssertEqual(HotkeyFormatter.keyName(from: 36, charactersIgnoringModifiers: "\r"), "return")
        XCTAssertEqual(HotkeyFormatter.keyName(from: 96, charactersIgnoringModifiers: nil), "f5")
        XCTAssertEqual(HotkeyFormatter.keyName(from: 123, charactersIgnoringModifiers: nil), "left")
    }

    func testDisplayStringFormatting() {
        XCTAssertEqual(HotkeyFormatter.displayString(mods: ["cmd", "alt"], key: "m"), "⌘ ⌥ M")
        XCTAssertEqual(HotkeyFormatter.displayString(mods: ["ctrl", "shift"], key: "space"), "⌃ ⇧ Space")
        XCTAssertEqual(HotkeyFormatter.displayString(mods: [], key: "f5"), "F5")
        XCTAssertEqual(HotkeyFormatter.displayString(mods: ["cmd"], key: ""), "")
    }

    func testComboValidation() {
        XCTAssertFalse(HotkeyFormatter.isValidCombo(mods: [], key: "a"))
        XCTAssertFalse(HotkeyFormatter.isValidCombo(mods: ["cmd"], key: ""))
        XCTAssertTrue(HotkeyFormatter.isValidCombo(mods: ["cmd", "alt"], key: "m"))
        XCTAssertTrue(HotkeyFormatter.isValidCombo(mods: [], key: "f5"))
    }
}
