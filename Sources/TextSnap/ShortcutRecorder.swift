import AppKit
import Carbon
import SwiftUI
import TextSnapCore

struct ShortcutRecorder: View {
    let record: (CaptureShortcut) -> Void
    let cancel: () -> Void
    @State private var error: String?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "keyboard").font(.system(size: 32)).foregroundStyle(.blue)
            Text("Press your new shortcut").font(.title2.weight(.semibold))
            Text("Use Command, Control, or Option with another key. You can also include Shift.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            if let error { Text(error).foregroundStyle(.red).font(.callout) }
            ShortcutKeyCapture(record: record, cancel: cancel, invalid: { error = $0 }).frame(height: 1)
            Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
        }.padding(28).frame(width: 370)
    }
}

private struct ShortcutKeyCapture: NSViewRepresentable {
    let record: (CaptureShortcut) -> Void
    let cancel: () -> Void
    let invalid: (String) -> Void

    func makeNSView(context: Context) -> ShortcutCaptureView {
        let view = ShortcutCaptureView()
        view.record = record
        view.cancel = cancel
        view.invalid = invalid
        return view
    }
    func updateNSView(_ view: ShortcutCaptureView, context: Context) {
        view.record = record
        view.cancel = cancel
        view.invalid = invalid
    }
}
