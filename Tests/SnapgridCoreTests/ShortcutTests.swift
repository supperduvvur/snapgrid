import Carbon.HIToolbox
import Foundation
import Testing
@testable import SnapgridCore

@Test func keyCodesMatchCarbon() {
    #expect(KeyCode.leftArrow == kVK_LeftArrow)
    #expect(KeyCode.upArrow == kVK_UpArrow)
    #expect(KeyCode.returnKey == kVK_Return)
    #expect(KeyCode.delete == kVK_Delete)
    #expect(KeyCode.forwardDelete == kVK_ForwardDelete)
    #expect(KeyCode.escape == kVK_Escape)
    #expect(KeyCode.u == kVK_ANSI_U)
    #expect(KeyCode.k == kVK_ANSI_K)
    #expect(KeyCode.t == kVK_ANSI_T)
    #expect(KeyCode.equal == kVK_ANSI_Equal)
    #expect(KeyCode.minus == kVK_ANSI_Minus)
    #expect(KeyCode.functionKeys == [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ])
}

@Test func everyActionHasAUniqueDefault() {
    let defaults = WindowAction.allCases.compactMap(\.defaultShortcut)
    #expect(defaults.count == WindowAction.allCases.count)
    #expect(Set(defaults).count == defaults.count)
}

@Test func overridesAndRemovals() {
    var map = ShortcutMap()
    let custom = KeyCombo(keyCode: KeyCode.a, modifiers: [.command, .shift])
    map.set(custom, for: .leftHalf)
    #expect(map.combo(for: .leftHalf) == custom)
    #expect(map.action(using: custom) == .leftHalf)
    #expect(map.action(using: custom, excluding: .leftHalf) == nil)

    map.set(nil, for: .rightHalf)
    #expect(map.combo(for: .rightHalf) == nil)

    // Setting a shortcut back to its default stores nothing.
    map.set(WindowAction.leftHalf.defaultShortcut, for: .leftHalf)
    map.set(WindowAction.rightHalf.defaultShortcut, for: .rightHalf)
    #expect(map.isDefault)
}

@Test func survivesEncoding() throws {
    var map = ShortcutMap()
    map.set(KeyCombo(keyCode: KeyCode.functionKeys[4], modifiers: []), for: .center)
    map.set(nil, for: .restore)
    let decoded = try JSONDecoder().decode(ShortcutMap.self, from: JSONEncoder().encode(map))
    #expect(decoded == map)
}

@Test func validation() {
    #expect(KeyCombo(keyCode: KeyCode.a, modifiers: [.option]).isValidGlobalShortcut)
    #expect(!KeyCombo(keyCode: KeyCode.a, modifiers: [.shift]).isValidGlobalShortcut)
    #expect(!KeyCombo(keyCode: KeyCode.a, modifiers: []).isValidGlobalShortcut)
    #expect(KeyCombo(keyCode: KeyCode.functionKeys[0], modifiers: []).isValidGlobalShortcut)
}
