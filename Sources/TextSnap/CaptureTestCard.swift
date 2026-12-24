import AppKit

final class CaptureTestCard: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        bounds.fill()
        ("TextSnap reads your screen" as NSString).draw(at: CGPoint(x: 30, y: 95), withAttributes: [.font: NSFont.systemFont(ofSize: 38), .foregroundColor: NSColor.black])
        ("Copy text with one shortcut" as NSString).draw(at: CGPoint(x: 30, y: 35), withAttributes: [.font: NSFont.systemFont(ofSize: 32), .foregroundColor: NSColor.black])
    }
}
