import AppKit
import ScreenCaptureKit
import TextSnapCore

@MainActor
struct ScreenCapture {
    func capture(_ selection: ScreenSelection, content: SCShareableContent, excludingSelf: Bool = true) async throws -> CGImage {
        guard let id = selection.screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let display = content.displays.first(where: { $0.displayID == id.uint32Value }) else {
            throw NSError(domain: "TextSnap.Capture", code: 1, userInfo: [NSLocalizedDescriptionKey: "This display is no longer available. Select the text again."])
        }
        let ownApps = excludingSelf ? content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier } : []
        let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
        let rect = SelectionGeometry.captureRect(selection: selection.rectangle, screen: selection.screen.frame)
        guard rect.width >= 2, rect.height >= 2 else {
            throw NSError(domain: "TextSnap.Capture", code: 2, userInfo: [NSLocalizedDescriptionKey: "Select a larger area of text."])
        }
        let configuration = SCStreamConfiguration()
        configuration.sourceRect = rect
        configuration.width = Int((rect.width * selection.screen.backingScaleFactor).rounded(.up))
        configuration.height = Int((rect.height * selection.screen.backingScaleFactor).rounded(.up))
        configuration.showsCursor = false
        configuration.captureResolution = .best
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
    }
}
