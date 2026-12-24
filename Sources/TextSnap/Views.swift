import SwiftUI
import ServiceManagement
import TextSnapCore

struct WelcomeView: View {
    let shortcut: String
    let capture: () -> Void
    let settings: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "text.viewfinder").font(.system(size: 44)).foregroundStyle(.blue)
            Text("Text you can take anywhere.").font(.system(size: 26, weight: .semibold))
            Text("Press \(shortcut), drag around any text on your screen, then paste it wherever you need it.")
                .font(.system(size: 15)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Label("Copied automatically to your clipboard", systemImage: "doc.on.clipboard")
            Label("Recognized privately on your Mac", systemImage: "lock.shield")
            Text("macOS will ask for Screen Recording access the first time you capture. TextSnap takes a still image of only the area you select.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Capture Text", action: capture).buttonStyle(.borderedProminent)
                Button("Settings…", action: settings)
            }
        }.padding(28).frame(width: 440)
    }
}

struct PreferencesView: View {
    @ObservedObject var settings: Settings
    let changeShortcut: (CaptureShortcut) -> Void
    let recordingChanged: (Bool) -> Void
    @State private var recording = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var error: String?

    var body: some View {
        Form {
            Picker("Capture shortcut", selection: $settings.shortcut) {
                ForEach(settings.shortcutChoices, id: \.self) { Text($0.displayName).tag($0) }
            }.onChange(of: settings.shortcut) { _, value in changeShortcut(value) }
            Button("Record Custom Shortcut…") {
                recordingChanged(true)
                recording = true
            }
            Picker("Text format", selection: $settings.format) {
                ForEach(TextFormat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Picker("Recognition mode", selection: $settings.recognitionQuality) {
                ForEach(RecognitionQuality.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Text("Fast copies text promptly. Accurate can improve difficult text, but may take much longer on some Macs.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Correct spelling while recognizing", isOn: $settings.correctLanguage)
            Text("Turn this off for codes, serial numbers, and exact character matching.").font(.caption).foregroundStyle(.secondary)
            Toggle("Play a sound after copying", isOn: $settings.sound)
            Toggle("Launch at login", isOn: $launchAtLogin).onChange(of: launchAtLogin) { _, enabled in
                do {
                    if enabled { try SMAppService.mainApp.register() }
                    else { try SMAppService.mainApp.unregister() }
                    if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                } catch {
                    self.error = error.localizedDescription
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }
            }
            LabeledContent("Recognition engine", value: "Apple Vision")
            Text("All text recognition happens on your Mac. Captures and recognized text are not saved to disk.")
                .font(.caption).foregroundStyle(.secondary)
            Button("Screen Recording Settings…") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
            }
        }
        .formStyle(.grouped).padding(8).frame(width: 470, height: 530)
        .sheet(isPresented: $recording, onDismiss: { recordingChanged(false) }) {
            ShortcutRecorder(record: { value in
                settings.customShortcut = value
                settings.shortcut = value
                recording = false
            }, cancel: { recording = false })
        }
        .alert("Could not update login setting", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }
}

struct PreviewView: View {
    @State var text: String
    let copy: (String) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Captured text").font(.title2.weight(.semibold))
                Spacer()
                Text("Already copied").font(.caption).foregroundStyle(.secondary)
            }
            TextEditor(text: $text).font(.system(size: 15)).border(.quaternary)
            HStack {
                Text("Edit the text, then copy it again.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Copy Text") { copy(text) }.buttonStyle(.borderedProminent).keyboardShortcut("c", modifiers: [.command, .shift])
            }
        }.padding(20).frame(minWidth: 500, minHeight: 320)
    }
}

struct ToastView: View {
    let message: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text(message).font(.system(size: 14, weight: .medium))
        }.padding(18).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
