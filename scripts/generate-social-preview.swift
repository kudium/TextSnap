import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let size = NSSize(width: 1280, height: 640)
let image = NSImage(size: size)
image.lockFocus()
NSColor(srgbRed: 0.055, green: 0.075, blue: 0.13, alpha: 1).setFill()
NSRect(origin: .zero, size: size).fill()
func text(_ value: String, x: CGFloat, y: CGFloat, width: CGFloat, font: NSFont, color: NSColor) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineBreakMode = .byWordWrapping
    (value as NSString).draw(in: NSRect(x: x, y: y, width: width, height: 100), withAttributes: [
        .font: font, .foregroundColor: color, .paragraphStyle: paragraph
    ])
}
if let icon = NSImage(contentsOf: root.appendingPathComponent("docs/icon.png")) {
    icon.draw(in: NSRect(x: 64, y: 445, width: 100, height: 100))
}
text("TextSnap", x: 64, y: 315, width: 560, font: .systemFont(ofSize: 66, weight: .bold), color: .white)
text("Select text. Copy instantly.", x: 64, y: 245, width: 570, font: .systemFont(ofSize: 30, weight: .medium), color: .white)
text("Local OCR for your Mac.", x: 64, y: 186, width: 530, font: .systemFont(ofSize: 25), color: NSColor(white: 0.7, alpha: 1))
text("⌘⇧2  •  Automatic clipboard copying", x: 64, y: 92, width: 570, font: .systemFont(ofSize: 23, weight: .medium), color: NSColor(srgbRed: 0.4, green: 0.72, blue: 1, alpha: 1))
text("Free and open source  /  github.com/kudium/TextSnap", x: 64, y: -8, width: 1100, font: .systemFont(ofSize: 21), color: NSColor(white: 0.7, alpha: 1))
if let preview = NSImage(contentsOf: root.appendingPathComponent("docs/screenshots/preview.png")) {
    preview.draw(in: NSRect(x: 662, y: 151, width: 560, height: 390))
}
image.unlockFocus()
var rect = NSRect(origin: .zero, size: size)
guard let cgImage = image.cgImage(forProposedRect: &rect, context: nil, hints: nil),
      let context = CGContext(data: nil, width: 1280, height: 640, bitsPerComponent: 8, bytesPerRow: 5120,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    fatalError("Could not generate social preview")
}
context.interpolationQuality = .high
context.draw(cgImage, in: CGRect(origin: .zero, size: size))
guard let output = context.makeImage(),
      let png = NSBitmapImageRep(cgImage: output).representation(using: .png, properties: [:]) else {
    fatalError("Could not generate social preview")
}
try png.write(to: root.appendingPathComponent("docs/social-preview.png"))
