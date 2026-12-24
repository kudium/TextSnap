import AppKit
import Carbon
import TextSnapCore

@MainActor
final class Settings: ObservableObject {
    private let defaults = UserDefaults.standard
    @Published var format: TextFormat { didSet { defaults.set(format.rawValue, forKey: "textFormat") } }
    @Published var correctLanguage: Bool { didSet { defaults.set(correctLanguage, forKey: "correctLanguage") } }
    @Published var recognitionQuality: RecognitionQuality { didSet { defaults.set(recognitionQuality.rawValue, forKey: "recognitionQuality") } }
    @Published var sound: Bool { didSet { defaults.set(sound, forKey: "sound") } }
    @Published var shortcut: CaptureShortcut { didSet { defaults.set(try? JSONEncoder().encode(shortcut), forKey: "shortcutDefinition") } }
    @Published var customShortcut: CaptureShortcut? { didSet { defaults.set(try? JSONEncoder().encode(customShortcut), forKey: "customShortcutDefinition") } }

    var shortcutChoices: [CaptureShortcut] {
        var choices = CaptureShortcut.presets
        if let customShortcut, !choices.contains(customShortcut) { choices.append(customShortcut) }
        return choices
    }

    init() {
        // Migrate the original app's preferences without reusing its stale permission identity.
        let oldDomain = defaults.persistentDomain(forName: "com.textlift.mac") ?? [:]
        for key in ["textFormat", "correctLanguage", "sound", "shortcut", "shortcutDefinition", "customShortcutDefinition", "hasLaunched"] {
            if defaults.object(forKey: key) == nil, let value = oldDomain[key] { defaults.set(value, forKey: key) }
        }
        format = TextFormat(rawValue: defaults.string(forKey: "textFormat") ?? "") ?? .lines
        correctLanguage = defaults.object(forKey: "correctLanguage") as? Bool ?? true
        recognitionQuality = RecognitionQuality(rawValue: defaults.string(forKey: "recognitionQuality") ?? "") ?? .fast
        sound = defaults.object(forKey: "sound") as? Bool ?? true
        if let data = defaults.data(forKey: "shortcutDefinition"),
           let decoded = try? JSONDecoder().decode(CaptureShortcut.self, from: data), decoded.isValid {
            shortcut = decoded
        } else {
            // Preserve an existing user's shortcut; new installations start with Command + Shift + 2.
            let legacyShortcut = defaults.string(forKey: "shortcut")
            shortcut = CaptureShortcut.presets.first { $0.displayName == legacyShortcut } ?? .commandShift2
        }
        if let data = defaults.data(forKey: "customShortcutDefinition"),
           let decoded = try? JSONDecoder().decode(CaptureShortcut.self, from: data), decoded.isValid {
            customShortcut = decoded
        }
    }
}

final class GlobalShortcut {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var action: (() -> Void)?

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, data in
            guard let data else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { shortcut.action?() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(_ shortcut: CaptureShortcut) throws {
        guard shortcut.isValid else {
            throw NSError(domain: "TextSnap.Shortcut", code: 1, userInfo: [NSLocalizedDescriptionKey: "Use Command, Control, or Option together with another key."])
        }
        let id = EventHotKeyID(signature: 0x544C4654, id: 1)
        var replacement: EventHotKeyRef?
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &replacement)
        guard status == noErr else {
            throw NSError(domain: "TextSnap.Shortcut", code: Int(status), userInfo: [
                NSLocalizedDescriptionKey: "This shortcut is already in use. Choose another shortcut in Settings.",
            ])
        }
        unregister()
        hotKey = replacement
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
