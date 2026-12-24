import AppKit
let destination = CommandLine.arguments[1]
let directory = URL(fileURLWithPath: destination)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let pixels = size * factor
        let image = NSImage(size: NSSize(width: pixels, height: pixels))
        image.lockFocus()
        let side = CGFloat(pixels)
        let square = NSBezierPath(roundedRect: NSRect(x: side * 0.08, y: side * 0.08, width: side * 0.84, height: side * 0.84), xRadius: side * 0.19, yRadius: side * 0.19)
        NSGradient(starting: NSColor(calibratedRed: 0.12, green: 0.46, blue: 0.96, alpha: 1), ending: NSColor(calibratedRed: 0.17, green: 0.23, blue: 0.74, alpha: 1))!.draw(in: square, angle: -90)
        NSColor.white.setStroke()
        let path = NSBezierPath()
        path.lineWidth = side * 0.035
        path.lineCapStyle = .round
        for (x, y, dx, dy) in [(0.28, 0.28, 1.0, 1.0), (0.72, 0.28, -1.0, 1.0), (0.28, 0.72, 1.0, -1.0), (0.72, 0.72, -1.0, -1.0)] {
            path.move(to: NSPoint(x: side * (x + dx * 0.1), y: side * y))
            path.line(to: NSPoint(x: side * x, y: side * y))
            path.line(to: NSPoint(x: side * x, y: side * (y + dy * 0.1)))
        }
        for (y, end) in [(0.6, 0.62), (0.5, 0.65), (0.4, 0.55)] {
            path.move(to: NSPoint(x: side * 0.38, y: side * y))
            path.line(to: NSPoint(x: side * end, y: side * y))
        }
        path.stroke()
        image.unlockFocus()
        let representation = NSBitmapImageRep(data: image.tiffRepresentation!)!
        let png = representation.representation(using: .png, properties: [:])!
        let suffix = factor == 2 ? "@2x" : ""
        try png.write(to: directory.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
