import AppKit
import TextSnapCore

struct ScreenSelection {
    let screen: NSScreen
    let rectangle: CGRect
}

@MainActor
final class RegionSelector {
    private var windows: [SelectionWindow] = []
    private var completion: ((ScreenSelection?) -> Void)?
    private var cursorPushed = false

    func begin(completion: @escaping (ScreenSelection?) -> Void) {
        guard self.completion == nil else { return }
        self.completion = completion
        NSCursor.crosshair.push()
        cursorPushed = true
        for screen in NSScreen.screens {
            let window = SelectionWindow(contentRect: screen.frame, styleMask: .borderless,
                                         backing: .buffered, defer: false, screen: screen)
            window.level = .screenSaver
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.isReleasedWhenClosed = false
            let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.finish = { [weak self] rectangle in
                guard let rectangle else { self?.finish(nil); return }
                let global = rectangle.offsetBy(dx: screen.frame.minX, dy: screen.frame.minY)
                self?.finish(ScreenSelection(screen: screen, rectangle: global))
            }
            window.contentView = view
            windows.append(window)
            window.makeKeyAndOrderFront(nil)
            window.makeFirstResponder(view)
        }
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }),
           let window = windows.first(where: { $0.frame == screen.frame }) {
            window.makeKeyAndOrderFront(nil)
        }
    }

    func cancel() { finish(nil) }

    private func finish(_ selection: ScreenSelection?) {
        guard let completion else { return }
        self.completion = nil
        for window in windows { window.orderOut(nil); window.close() }
        windows.removeAll()
        if cursorPushed { NSCursor.pop(); cursorPushed = false }
        completion(selection)
    }
}

final class SelectionWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class SelectionView: NSView {
    var finish: ((CGRect?) -> Void)?
    private var start: CGPoint?
    private var selection = CGRect.zero
    override var acceptsFirstResponder: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        bounds.fill()
        if !selection.isEmpty {
            NSColor.clear.setFill()
            selection.fill(using: .copy)
            NSColor.white.setStroke()
            let outline = NSBezierPath(rect: selection.insetBy(dx: 0.5, dy: 0.5))
            outline.lineWidth = 1
            outline.stroke()
        }
        let instructions = "Drag to select text • Esc to cancel"
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white,
        ]
        let size = (instructions as NSString).size(withAttributes: attributes)
        let box = CGRect(x: (bounds.width - size.width) / 2 - 18, y: bounds.height - 88,
                         width: size.width + 36, height: 44)
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: box, xRadius: 12, yRadius: 12).fill()
        (instructions as NSString).draw(at: CGPoint(x: box.minX + 18, y: box.minY + 12), withAttributes: attributes)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        start = convert(event.locationInWindow, from: nil)
        selection = .zero
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let point = convert(event.locationInWindow, from: nil)
        selection = CGRect(x: min(start.x, point.x), y: min(start.y, point.y),
                           width: abs(point.x - start.x), height: abs(point.y - start.y)).intersection(bounds)
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        if selection.width >= 4 && selection.height >= 4 { finish?(selection) }
        else { start = nil; selection = .zero; needsDisplay = true }
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finish?(nil) }
        else { super.keyDown(with: event) }
    }
}
