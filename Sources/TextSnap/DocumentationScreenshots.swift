import AppKit
import SwiftUI
import ScreenCaptureKit
import TextSnapCore

/// Export the real interface using only the documentation window's pixels.
/// Sample text is fictional; this never reads or changes the system clipboard.
@MainActor
enum DocumentationScreenshots {
    static func export(to directory: URL, settings: Settings) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let windows: [(String, NSWindow)] = [
            ("welcome", window(title: "Welcome to TextSnap", view: WelcomeView(
                shortcut: settings.shortcut.displayName, capture: {}, settings: {}))),
            ("settings", window(title: "TextSnap Settings", view: PreferencesView(
                settings: settings, changeShortcut: { _ in }, recordingChanged: { _ in }))),
            ("preview", window(title: "TextSnap: Captured Text", view: PreviewView(
                text: "TextSnap reads your screen.\n\nSelect text from an image, a PDF, or any app.\nPress Command + V to paste it where you need it.", copy: { _ in })))
        ]
        for (name, window) in windows {
            window.center()
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(nanoseconds: 300_000_000)
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let ownWindow = content.windows.first(where: {
                $0.windowID == UInt32(window.windowNumber) && $0.owningApplication?.processID == getpid()
            }) else {
                throw NSError(domain: "TextSnap.Screenshots", code: 1, userInfo: [NSLocalizedDescriptionKey: "The documentation window is unavailable."])
            }
            let filter = SCContentFilter(desktopIndependentWindow: ownWindow)
            let configuration = SCStreamConfiguration()
            configuration.width = Int(window.frame.width * 2)
            configuration.height = Int(window.frame.height * 2)
            configuration.showsCursor = false
            configuration.ignoreShadowsSingleWindow = true
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw TextRecognitionError.preparationFailed
            }
            try png.write(to: directory.appendingPathComponent("\(name).png"), options: .atomic)
            window.close()
        }
    }

    private static func window<V: View>(title: String, view: V) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        return window
    }
}
