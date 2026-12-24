import AppKit
import SwiftUI
import TextSnapCore
import UniformTypeIdentifiers
import ScreenCaptureKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    let settings = Settings()
    private let shortcut = GlobalShortcut()
    private let selector = RegionSelector()
    private var engine: any TextRecognitionEngine { VisionEngine(quality: settings.recognitionQuality) }
    private var item: NSStatusItem!
    private var captureItem: NSMenuItem!
    private var previewItem: NSMenuItem!
    private var settingsWindow: NSWindow?
    private var welcomeWindow: NSWindow?
    private var previewWindow: NSWindow?
    private var toastWindow: NSPanel?
    private var toastTimer: Timer?
    private var lastText: String?
    private var busy = false
    private var activePreset: CaptureShortcut?
    private var shortcutSuspended = false
    private var previousApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let index = CommandLine.arguments.firstIndex(of: "--documentation-screenshots"),
           CommandLine.arguments.indices.contains(index + 1) {
            let directory = URL(fileURLWithPath: CommandLine.arguments[index + 1], isDirectory: true)
            Task {
                do {
                    try await DocumentationScreenshots.export(to: directory, settings: settings)
                    NSApp.terminate(nil)
                } catch {
                    fputs("Screenshot export failed: \(error.localizedDescription)\n", stderr)
                    exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--self-test") {
            Task { await runSelfTest() }
            return
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "TextSnap")
        item.button?.image?.isTemplate = true
        item.button?.toolTip = "TextSnap: capture text from your screen"
        let menu = NSMenu()
        menu.autoenablesItems = false
        let title = NSMenuItem(title: "TextSnap", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        captureItem = addItem("Capture Text   \(settings.shortcut.displayName)", action: #selector(captureText), to: menu)
        addItem("Read Text from Image…", action: #selector(openImage), to: menu)
        previewItem = addItem("Show Last Text…", action: #selector(showPreview), to: menu)
        previewItem.isEnabled = false
        menu.addItem(.separator())
        addItem("Settings…", action: #selector(showSettings), to: menu)
        addItem("How to Use TextSnap…", action: #selector(showWelcome), to: menu)
        menu.addItem(.separator())
        addItem("Quit TextSnap", action: #selector(quit), to: menu)
        item.menu = menu
        let mainMenu = NSMenu()
        let appMenu = NSMenuItem(title: "TextSnap", action: nil, keyEquivalent: "")
        appMenu.submenu = menu.copy() as? NSMenu
        appMenu.submenu?.autoenablesItems = true
        mainMenu.addItem(appMenu)
        NSApp.mainMenu = mainMenu
        shortcut.action = { [weak self] in self?.captureText() }
        updateShortcut(settings.shortcut)
        if CommandLine.arguments.contains("--capture-self-test") {
            Task { await runCaptureTest() }
        }
        if CommandLine.arguments.contains("--screen-access-check") {
            Task {
                let result: [String: Any]
                do {
                    _ = try await authorizedContent()
                    result = ["authorized": true, "bundlePath": Bundle.main.bundlePath, "coreGraphicsAuthorized": CGPreflightScreenCaptureAccess()]
                } catch {
                    let failure = error as NSError
                    result = ["authorized": false, "domain": failure.domain, "code": failure.code, "bundlePath": Bundle.main.bundlePath, "coreGraphicsAuthorized": CGPreflightScreenCaptureAccess()]
                }
                if let data = try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]) {
                    try? data.write(to: URL(fileURLWithPath: "/tmp/TextSnap-screen-access.json"), options: .atomic)
                }
            }
        }
        if !UserDefaults.standard.bool(forKey: "hasLaunched") {
            UserDefaults.standard.set(true, forKey: "hasLaunched")
            showWelcome()
        }
    }

    @discardableResult
    private func addItem(_ title: String, action: Selector, to menu: NSMenu) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: "")
        menuItem.target = self
        menu.addItem(menuItem)
        return menuItem
    }

    func updateShortcut(_ preset: CaptureShortcut, force: Bool = false) {
        guard !shortcutSuspended, force || preset != activePreset else { return }
        do {
            try shortcut.register(preset)
            activePreset = preset
            setCaptureTitle("Capture Text   \(preset.displayName)")
        } catch {
            if let activePreset {
                settings.shortcut = activePreset
                if force { try? shortcut.register(activePreset) }
            }
            showError(error)
        }
    }

    private func setCaptureTitle(_ title: String) {
        captureItem.title = title
        for menuItem in NSApp.mainMenu?.items.first?.submenu?.items ?? [] where menuItem.action == #selector(captureText) {
            menuItem.title = title
        }
    }

    func setShortcutRecording(_ recording: Bool) {
        shortcutSuspended = recording
        if recording { shortcut.unregister() }
        else { updateShortcut(settings.shortcut, force: true) }
    }

    @objc func captureText() {
        guard !busy else { return }
        previousApp = NSWorkspace.shared.frontmostApplication
        busy = true
        captureItem.isEnabled = false
        Task {
            do {
                // ScreenCaptureKit is the authority for the API we use. CoreGraphics
                // preflight can report false even when this capture API is authorized.
                let content = try await authorizedContent()
                self.beginSelection(content: content)
            } catch {
                self.finishOperation()
                let failure = error as NSError
                if failure.domain == SCStreamErrorDomain && failure.code == SCStreamError.Code.userDeclined.rawValue {
                    self.showScreenPermissionHelp()
                } else { self.showError(error) }
            }
        }
    }

    private func authorizedContent() async throws -> SCShareableContent {
        do {
            return try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            let failure = error as NSError
            guard failure.domain == SCStreamErrorDomain,
                  failure.code == SCStreamError.Code.userDeclined.rawValue else { throw error }
            // A shareable-content query can fail without displaying the native consent
            // request. Ask macOS explicitly, then retry only if it confirms access.
            guard CGRequestScreenCaptureAccess() else { throw error }
            return try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        }
    }

    private func beginSelection(content: SCShareableContent) {
        welcomeWindow?.orderOut(nil)
        settingsWindow?.orderOut(nil)
        previewWindow?.orderOut(nil)
        NSApp.activate(ignoringOtherApps: true)
        selector.begin { [weak self] selection in
            guard let self else { return }
            guard let selection else { self.finishOperation(); return }
            Task {
                do {
                    let image = try await ScreenCapture().capture(selection, content: content)
                    try await self.recognizeAndCopy(image)
                } catch { self.showError(error) }
                self.finishOperation()
            }
        }
    }

    private func showScreenPermissionHelp() {
        let alert = NSAlert()
        alert.messageText = "macOS has not granted TextSnap screen access"
        alert.informativeText = "In System Settings > Privacy & Security > Screen Recording, enable the copy of TextSnap in your Applications folder. If it is already enabled, turn it off and back on, then quit and reopen TextSnap. TextSnap will only show this message when macOS rejects a capture request."
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(captureText) || menuItem.action == #selector(openImage) { return !busy }
        if menuItem.action == #selector(showPreview) { return lastText != nil }
        return menuItem.action != nil
    }

    private func recognizeAndCopy(_ image: CGImage) async throws {
        item.button?.image = NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Reading text")
        item.button?.toolTip = "TextSnap is reading the selected text…"
        setCaptureTitle("Reading text…")
        let lines = try await engine.recognize(image, correctLanguage: settings.correctLanguage)
        let text = TextFormatter.format(lines, as: settings.format)
        try ClipboardWriter.copy(text)
        lastText = text
        previewItem.isEnabled = true
        if settings.sound { NSSound(named: "Pop")?.play() }
        showToast("Text copied. Ready to paste.")
    }

    private func finishOperation() {
        busy = false
        captureItem.isEnabled = true
        setCaptureTitle("Capture Text   \(settings.shortcut.displayName)")
        item.button?.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "TextSnap")
        item.button?.image?.isTemplate = true
        item.button?.toolTip = "TextSnap: capture text from your screen"
        if let previousApp, previousApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp.activate(options: [])
        }
        previousApp = nil
    }

    @objc private func openImage() {
        guard !busy else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .bmp]
        panel.allowsMultipleSelection = false
        panel.message = "Choose an image to recognize and copy its text."
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return }
        busy = true
        captureItem.isEnabled = false
        Task {
            do { try await recognizeAndCopy(image) }
            catch { showError(error) }
            finishOperation()
        }
    }

    @objc func showSettings() {
        if settingsWindow == nil {
            settingsWindow = window(title: "TextSnap Settings", view: PreferencesView(settings: settings, changeShortcut: { [weak self] in self?.updateShortcut($0) }, recordingChanged: { [weak self] in self?.setShortcutRecording($0) }))
        }
        present(settingsWindow!)
    }

    @objc func showWelcome() {
        welcomeWindow = window(title: "Welcome to TextSnap", view: WelcomeView(shortcut: settings.shortcut.displayName,
            capture: { [weak self] in self?.captureText() }, settings: { [weak self] in self?.showSettings() }))
        present(welcomeWindow!)
    }

    @objc private func showPreview() {
        guard let lastText else { return }
        previewWindow?.close()
        previewWindow = window(title: "TextSnap: Captured Text", view: PreviewView(text: lastText, copy: { [weak self] text in
            do { try ClipboardWriter.copy(text); self?.lastText = text; self?.showToast("Text copied. Ready to paste.") }
            catch { self?.showError(error) }
        }), resizable: true)
        present(previewWindow!)
    }

    private func window<V: View>(title: String, view: V, resizable: Bool = false) -> NSWindow {
        let controller = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: controller)
        window.title = title
        window.styleMask = [.titled, .closable, .miniaturizable]
        if resizable { window.styleMask.insert(.resizable) }
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private func present(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func showToast(_ message: String) {
        toastTimer?.invalidate()
        toastWindow?.close()
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 280, height: 58), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: ToastView(message: message))
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
            panel.setFrameOrigin(CGPoint(x: screen.visibleFrame.midX - 140, y: screen.visibleFrame.minY + 60))
        }
        panel.orderFrontRegardless()
        toastWindow = panel
        toastTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.toastWindow?.orderOut(nil) }
        }
    }

    private func showError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "TextSnap could not complete this capture"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func quit() {
        selector.cancel()
        NSApp.terminate(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func runCaptureTest() async {
        let testStarted = Date()
        var result: [String: Any]
        busy = true
        captureItem.isEnabled = false
        let view = CaptureTestCard(frame: CGRect(x: 0, y: 0, width: 800, height: 180))
        let window = NSWindow(contentRect: view.bounds, styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "TextSnap Capture Test"
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView = view
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        do {
            try await Task.sleep(nanoseconds: 300_000_000)
            guard let screen = window.screen else { throw ClipboardError.emptyText }
            let selection = ScreenSelection(screen: screen, rectangle: window.convertToScreen(view.bounds))
            let content = try await authorizedContent()
            guard let visibleWindow = content.windows.first(where: { $0.windowID == UInt32(window.windowNumber) }), visibleWindow.isOnScreen else {
                throw NSError(domain: "TextSnap.CaptureTest", code: 2, userInfo: [NSLocalizedDescriptionKey: "The generated test window is not visible to ScreenCaptureKit."])
            }
            let captureRect = SelectionGeometry.captureRect(selection: selection.rectangle, screen: screen.frame)
            let geometry: [String: Any] = ["stage": "capturing", "windowFrame": NSStringFromRect(visibleWindow.frame), "selection": NSStringFromRect(selection.rectangle), "sourceRect": NSStringFromRect(captureRect), "screen": NSStringFromRect(screen.frame)]
            if let data = try? JSONSerialization.data(withJSONObject: geometry, options: [.sortedKeys]) {
                try? data.write(to: URL(fileURLWithPath: "/tmp/TextSnap-capture-test.json"), options: .atomic)
            }
            // This diagnostic captures our generated card, rather than excluding our own windows.
            let captureStarted = Date()
            let image = try await ScreenCapture().capture(selection, content: content, excludingSelf: false)
            let captureMilliseconds = Date().timeIntervalSince(captureStarted) * 1000
            let recognitionStarted = Date()
            let lines = try await engine.recognize(image, correctLanguage: true)
            let recognitionMilliseconds = Date().timeIntervalSince(recognitionStarted) * 1000
            let text = TextFormatter.format(lines, as: .lines)
            let expected = "TextSnap reads your screen\nCopy text with one shortcut"
            let normalizedText = text.lowercased().filter { $0.isLetter || $0.isNumber }
            let normalizedExpected = expected.lowercased().filter { $0.isLetter || $0.isNumber }
            guard normalizedText == normalizedExpected else {
                let knownWords = Set(expected.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init))
                let words = text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
                let safeWords = words.filter { knownWords.contains($0) }.joined(separator: " ")
                throw NSError(domain: "TextSnap.CaptureTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "Capture mismatch: \(image.width)x\(image.height), \(lines.count) lines, \(text.count) characters. Matched fixture words: \(safeWords)"])
            }
            let clipboard = NSPasteboard(name: .init("TextSnap.CaptureTest.\(UUID().uuidString)"))
            defer { clipboard.releaseGlobally() }
            try ClipboardWriter.copy(text, to: clipboard)
            guard clipboard.string(forType: .string) == text else { throw ClipboardError.writeFailed }
            result = ["success": true, "lines": lines.count, "width": image.width, "height": image.height, "bundlePath": Bundle.main.bundlePath,
                      "captureMilliseconds": captureMilliseconds, "recognitionMilliseconds": recognitionMilliseconds,
                      "totalMilliseconds": Date().timeIntervalSince(testStarted) * 1000]
            showToast("Capture test passed. Ready to use.")
        } catch {
            let failure = error as NSError
            result = ["success": false, "domain": failure.domain, "code": failure.code, "message": failure.localizedDescription]
        }
        window.close()
        finishOperation()
        if let data = try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: "/tmp/TextSnap-capture-test.json"), options: .atomic)
        }
    }

    private func runSelfTest() async {
        do {
            let image = NSImage(size: CGSize(width: 800, height: 180))
            image.lockFocus()
            NSColor.white.setFill()
            CGRect(x: 0, y: 0, width: 800, height: 180).fill()
            ("TextSnap reads your screen" as NSString).draw(at: CGPoint(x: 30, y: 95), withAttributes: [.font: NSFont.systemFont(ofSize: 38), .foregroundColor: NSColor.black])
            ("Copy text with one shortcut" as NSString).draw(at: CGPoint(x: 30, y: 35), withAttributes: [.font: NSFont.systemFont(ofSize: 32), .foregroundColor: NSColor.black])
            image.unlockFocus()
            var rectangle = CGRect(origin: .zero, size: image.size)
            guard let cgImage = image.cgImage(forProposedRect: &rectangle, context: nil, hints: nil) else { throw ClipboardError.emptyText }
            let lines = try await engine.recognize(cgImage, correctLanguage: true)
            let text = TextFormatter.format(lines, as: .lines)
            guard text.lowercased() == "textsnap reads your screen\ncopy text with one shortcut" else {
                throw NSError(domain: "TextSnap.Test", code: 1, userInfo: [NSLocalizedDescriptionKey: "OCR fixture did not match: \(text)"])
            }
            let clipboard = NSPasteboard(name: .init("TextSnap.SelfTest.\(UUID().uuidString)"))
            defer { clipboard.releaseGlobally() }
            try ClipboardWriter.copy(text, to: clipboard)
            guard clipboard.string(forType: .string) == text else { throw ClipboardError.writeFailed }
            print("PASS: Apple Vision recognized two lines and the clipboard contains the expected text.")
            NSApp.terminate(nil)
        } catch {
            fputs("FAIL: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }
}
