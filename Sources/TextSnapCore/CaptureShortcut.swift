import Foundation
import Carbon

public struct CaptureShortcut: Codable, Hashable, Sendable {
    public let keyCode: UInt32
    public let modifiers: UInt32
    public let keyLabel: String

    public init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    public var isValid: Bool {
        let required = UInt32(cmdKey | controlKey | optionKey)
        let allowed = required | UInt32(shiftKey)
        return keyCode < 128 && modifiers & required != 0 && modifiers & ~allowed == 0 && !keyLabel.isEmpty
    }

    public var displayName: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        return result + keyLabel
    }

    public static let commandShift2 = CaptureShortcut(keyCode: UInt32(kVK_ANSI_2), modifiers: UInt32(cmdKey | shiftKey), keyLabel: "2")
    public static let controlOptionCommandT = CaptureShortcut(keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(controlKey | optionKey | cmdKey), keyLabel: "T")
    public static let controlShiftT = CaptureShortcut(keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(controlKey | shiftKey), keyLabel: "T")
    public static let presets = [commandShift2, controlOptionCommandT, controlShiftT]
}
