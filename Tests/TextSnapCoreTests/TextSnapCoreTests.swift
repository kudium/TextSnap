import XCTest
import AppKit
@testable import TextSnapCore

final class TextSnapCoreTests: XCTestCase {
    func testDefaultAndCustomShortcutsCanBePersisted() throws {
        XCTAssertEqual(CaptureShortcut.commandShift2.keyCode, 19)
        XCTAssertEqual(CaptureShortcut.commandShift2.displayName, "⌘⇧2")
        XCTAssertTrue(CaptureShortcut.commandShift2.isValid)
        let custom = CaptureShortcut(keyCode: 5, modifiers: 256 | 512 | 2048, keyLabel: "G")
        XCTAssertTrue(custom.isValid)
        XCTAssertEqual(try JSONDecoder().decode(CaptureShortcut.self, from: JSONEncoder().encode(custom)), custom)
        XCTAssertFalse(CaptureShortcut(keyCode: 5, modifiers: 0, keyLabel: "G").isValid)
        XCTAssertFalse(CaptureShortcut(keyCode: 5, modifiers: 512, keyLabel: "G").isValid)
        XCTAssertFalse(CaptureShortcut(keyCode: 200, modifiers: 256, keyLabel: "G").isValid)
    }

    @MainActor
    func testShortcutRecorderCapturesModifiersAndNumberKey() throws {
        let view = ShortcutCaptureView()
        var captured: CaptureShortcut?
        var rejected = false
        var cancelled = false
        view.record = { captured = $0 }
        view.invalid = { _ in rejected = true }
        view.cancel = { cancelled = true }
        let chord = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.command, .shift], timestamp: 0, windowNumber: 0, context: nil, characters: "@", charactersIgnoringModifiers: "@", isARepeat: false, keyCode: 19))
        XCTAssertTrue(view.performKeyEquivalent(with: chord))
        XCTAssertEqual(captured, .commandShift2)
        XCTAssertFalse(rejected)
        XCTAssertFalse(cancelled)
        captured = nil
        let bare = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, characters: "t", charactersIgnoringModifiers: "t", isARepeat: false, keyCode: 17))
        view.keyDown(with: bare)
        XCTAssertTrue(rejected)
        XCTAssertNil(captured)
        let escape = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
        view.keyDown(with: escape)
        XCTAssertTrue(cancelled)
    }

    func testCompatibilityLanguageVariants() {
        XCTAssertEqual(RecognitionLanguages.compatibleLanguage(preferred: ["en-CA"]), "en-US")
        XCTAssertEqual(RecognitionLanguages.compatibleLanguage(preferred: ["fr-CA"]), "fr-FR")
        XCTAssertEqual(RecognitionLanguages.compatibleLanguage(preferred: ["zh-HK"]), "zh-Hant")
        XCTAssertEqual(RecognitionLanguages.compatibleLanguage(preferred: ["zh-Hans-CN"]), "zh-Hans")
        XCTAssertEqual(RecognitionLanguages.compatibleLanguage(preferred: ["ja-JP", "de-DE"]), "de-DE")
        XCTAssertEqual(RecognitionLanguages.compatibleLanguage(preferred: []), "en-US")
    }

    func testReadingOrderAndParagraphMode() {
        let lines = [
            RecognizedLine(text: "Second row", confidence: 1, bounds: CGRect(x: 0.1, y: 0.3, width: 0.6, height: 0.1)),
            RecognizedLine(text: "world", confidence: 1, bounds: CGRect(x: 0.5, y: 0.705, width: 0.3, height: 0.1)),
            RecognizedLine(text: " Hello ", confidence: 1, bounds: CGRect(x: 0.1, y: 0.7, width: 0.3, height: 0.1)),
        ]
        XCTAssertEqual(TextFormatter.format(lines, as: .lines), "Hello world\nSecond row")
        XCTAssertEqual(TextFormatter.format(lines, as: .paragraph), "Hello world Second row")
    }

    func testSelectionOnMainAndOffsetDisplays() {
        XCTAssertEqual(SelectionGeometry.captureRect(selection: CGRect(x: 100, y: 500, width: 200, height: 100),
            screen: CGRect(x: 0, y: 0, width: 1440, height: 900)), CGRect(x: 100, y: 300, width: 200, height: 100))
        XCTAssertEqual(SelectionGeometry.captureRect(selection: CGRect(x: -1800, y: 200, width: 300, height: 100),
            screen: CGRect(x: -1920, y: -180, width: 1920, height: 1080)), CGRect(x: 120, y: 600, width: 300, height: 100))
        XCTAssertEqual(SelectionGeometry.captureRect(selection: CGRect(x: -20, y: 880, width: 100, height: 100),
            screen: CGRect(x: 0, y: 0, width: 1440, height: 900)), CGRect(x: 0, y: 0, width: 80, height: 20))
        XCTAssertEqual(SelectionGeometry.captureRect(selection: CGRect(x: 2000, y: 0, width: 100, height: 100),
            screen: CGRect(x: 0, y: 0, width: 1440, height: 900)), .zero)
    }

    @MainActor
    func testEmptyResultPreservesClipboardAndSuccessfulCopyWritesText() throws {
        let clipboard = NSPasteboard(name: .init("TextSnap.Tests.\(UUID().uuidString)"))
        defer { clipboard.releaseGlobally() }
        clipboard.setString("Existing clipboard", forType: .string)
        XCTAssertThrowsError(try ClipboardWriter.copy(" \n ", to: clipboard))
        XCTAssertEqual(clipboard.string(forType: .string), "Existing clipboard")
        try ClipboardWriter.copy("New recognized text\nSecond line", to: clipboard)
        XCTAssertEqual(clipboard.string(forType: .string), "New recognized text\nSecond line")
    }

    func testPreparationNormalizesGrayscaleAndBoundsExtremeAspectRatios() throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 5000, height: 8, bitsPerComponent: 8, bytesPerRow: 5000,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        let image = try XCTUnwrap(context.makeImage())
        let prepared = try OCRImagePreparation.prepare(image)
        XCTAssertEqual(prepared.width, 4096)
        XCTAssertGreaterThanOrEqual(prepared.height, 64)
        XCTAssertEqual(prepared.bitsPerComponent, 8)
        XCTAssertEqual(prepared.colorSpace?.model, .rgb)
    }

    func testTinyBlankImageDoesNotThrowReaderError() async throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        let image = try XCTUnwrap(context.makeImage())
        let lines = try await VisionEngine().recognize(image, correctLanguage: true)
        XCTAssertTrue(lines.isEmpty)
    }

    @MainActor
    func testThinTextSelectionIsRecognized() async throws {
        let image = NSImage(size: CGSize(width: 400, height: 24))
        image.lockFocus()
        NSColor.white.setFill()
        CGRect(x: 0, y: 0, width: 400, height: 24).fill()
        ("Copy thin lines" as NSString).draw(at: CGPoint(x: 5, y: 2), withAttributes: [.font: NSFont.systemFont(ofSize: 17), .foregroundColor: NSColor.black])
        image.unlockFocus()
        var rect = CGRect(origin: .zero, size: image.size)
        let cgImage = try XCTUnwrap(image.cgImage(forProposedRect: &rect, context: nil, hints: nil))
        let lines = try await VisionEngine().recognize(cgImage, correctLanguage: false)
        XCTAssertEqual(TextFormatter.format(lines, as: .lines).lowercased(), "copy thin lines")
    }

    func testProvidedErrorScreenshotIsRecognized() async throws {
        guard let path = ProcessInfo.processInfo.environment["TEXTSNAP_TEST_IMAGE"] else { throw XCTSkip("No local regression image supplied") }
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let lines = try await VisionEngine().recognize(image, correctLanguage: true)
        let text = TextFormatter.format(lines, as: .paragraph).lowercased()
        XCTAssertTrue(text.contains("textsnap"))
        XCTAssertTrue(text.contains("capture"))
    }

    @MainActor
    func testActualVisionRecognition() async throws {
        let image = NSImage(size: CGSize(width: 900, height: 180))
        image.lockFocus()
        NSColor.white.setFill()
        CGRect(x: 0, y: 0, width: 900, height: 180).fill()
        ("TextSnap reads your screen" as NSString).draw(at: CGPoint(x: 30, y: 95), withAttributes: [.font: NSFont.systemFont(ofSize: 38), .foregroundColor: NSColor.black])
        ("Copy text with one shortcut" as NSString).draw(at: CGPoint(x: 30, y: 35), withAttributes: [.font: NSFont.systemFont(ofSize: 32), .foregroundColor: NSColor.black])
        image.unlockFocus()
        var rect = CGRect(origin: .zero, size: image.size)
        let cgImage = try XCTUnwrap(image.cgImage(forProposedRect: &rect, context: nil, hints: nil))
        let started = Date()
        let result = try await VisionEngine().recognize(cgImage, correctLanguage: true)
        XCTAssertLessThan(Date().timeIntervalSince(started), 5, "First recognition must not enter the thirty-second accelerator startup path")
        XCTAssertEqual(TextFormatter.format(result, as: .lines).lowercased(), "textsnap reads your screen\ncopy text with one shortcut")
    }

    func testFastRecognitionOfRetinaSizedCaptureAvoidsStartupStall() async throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 1600, height: 360, bitsPerComponent: 8,
                                             bytesPerRow: 6400, space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSColor.white.setFill()
        CGRect(x: 0, y: 0, width: 1600, height: 360).fill()
        ("TextSnap reads your screen" as NSString).draw(at: CGPoint(x: 60, y: 190), withAttributes: [.font: NSFont.systemFont(ofSize: 76), .foregroundColor: NSColor.black])
        ("Copy text with one shortcut" as NSString).draw(at: CGPoint(x: 60, y: 70), withAttributes: [.font: NSFont.systemFont(ofSize: 64), .foregroundColor: NSColor.black])
        NSGraphicsContext.restoreGraphicsState()
        let image = try XCTUnwrap(context.makeImage())
        let engine = VisionEngine()
        XCTAssertEqual(engine.quality, .fast)
        let started = Date()
        let lines = try await engine.recognize(image, correctLanguage: true)
        XCTAssertLessThan(Date().timeIntervalSince(started), 3)
        XCTAssertEqual(TextFormatter.format(lines, as: .lines).lowercased(), "textsnap reads your screen\ncopy text with one shortcut")
    }
}
