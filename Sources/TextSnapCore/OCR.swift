import Foundation
import CoreGraphics
import Vision

public struct RecognizedLine: Sendable {
    public let text: String
    public let confidence: Float
    public let bounds: CGRect

    public init(text: String, confidence: Float, bounds: CGRect) {
        self.text = text
        self.confidence = confidence
        self.bounds = bounds
    }
}

public protocol TextRecognitionEngine: Sendable {
    var name: String { get }
    func recognize(_ image: CGImage, correctLanguage: Bool) async throws -> [RecognizedLine]
}

public enum RecognitionQuality: String, CaseIterable, Sendable {
    case fast = "Fast"
    case accurate = "Accurate"
}

public struct VisionEngine: TextRecognitionEngine {
    public let name = "Apple Vision"
    public let quality: RecognitionQuality
    public init(quality: RecognitionQuality = .fast) { self.quality = quality }

    public func recognize(_ image: CGImage, correctLanguage: Bool) async throws -> [RecognizedLine] {
        try await withCheckedThrowingContinuation { continuation in
            // Vision performs synchronous work. Keep it off the main actor and the
            // cooperative Swift task pool, using a dedicated GCD worker instead.
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let prepared = try OCRImagePreparation.prepare(image)
                    do {
                        let level: VNRequestTextRecognitionLevel = quality == .fast ? .fast : .accurate
                        continuation.resume(returning: try Self.perform(prepared, level: level, correctLanguage: correctLanguage))
                    } catch {
                        guard quality == .accurate else {
                            continuation.resume(throwing: TextRecognitionError.recognitionFailed)
                            return
                        }
                        do { continuation.resume(returning: try Self.perform(prepared, level: .fast, correctLanguage: correctLanguage)) }
                        catch { continuation.resume(throwing: TextRecognitionError.recognitionFailed) }
                    }
                } catch { continuation.resume(throwing: error) }
            }
        }
    }

    private static func perform(_ image: CGImage, level: VNRequestTextRecognitionLevel,
                                correctLanguage: Bool) throws -> [RecognizedLine] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = level
        request.usesLanguageCorrection = correctLanguage
        // Revision 3's E5RT backend fails on some Macs and can stall for a minute.
        // Use the supported revision 2 compatibility model with CPU execution.
        let compatibilityRevision = 2
        if VNRecognizeTextRequest.supportedRevisions.contains(compatibilityRevision) {
            request.revision = compatibilityRevision
            request.automaticallyDetectsLanguage = false
            // These are the documented language families for the compatibility
            // model. Avoid discovery calls that initialize unwanted model backends.
            request.recognitionLanguages = [RecognitionLanguages.compatibleLanguage(preferred: Locale.preferredLanguages)]
        } else {
            request.automaticallyDetectsLanguage = true
        }
        if request.revision == compatibilityRevision {
            // The compatibility text reader can still initialize its GPU backend when
            // only modern per-stage devices are assigned. This retained public flag
            // enforces CPU execution for nested requests. Fast mode also avoids the
            // accurate reader's size-dependent initialization stall on affected Macs.
            request.usesCPUOnly = true
        }
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return (request.results ?? []).compactMap { observation in
            guard let candidate = observation.topCandidates(1).first,
                  !candidate.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return RecognizedLine(text: candidate.string, confidence: candidate.confidence, bounds: observation.boundingBox)
        }
    }
}

public enum TextFormat: String, CaseIterable, Sendable {
    case lines = "Keep line breaks"
    case paragraph = "Single paragraph"
}

public enum TextFormatter {
    public static func format(_ lines: [RecognizedLine], as format: TextFormat) -> String {
        // Vision's coordinate origin is bottom-left. Group fragments by vertical overlap,
        // then order each row from left to right. Avoid a non-transitive fuzzy comparator.
        let sorted = lines.sorted { $0.bounds.midY > $1.bounds.midY }
        var rows: [[RecognizedLine]] = []
        for line in sorted {
            if let index = rows.firstIndex(where: { row in
                guard let anchor = row.first else { return false }
                let overlap = min(anchor.bounds.maxY, line.bounds.maxY) - max(anchor.bounds.minY, line.bounds.minY)
                return overlap > min(anchor.bounds.height, line.bounds.height) * 0.5
            }) {
                rows[index].append(line)
            } else { rows.append([line]) }
        }
        let textRows = rows.map { row in
            row.sorted { $0.bounds.minX < $1.bounds.minX }
                .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }.joined(separator: " ")
        }.filter { !$0.isEmpty }
        return textRows.joined(separator: format == .lines ? "\n" : " ")
    }
}

public enum SelectionGeometry {
    /// Convert AppKit's bottom-left screen coordinates to ScreenCaptureKit's top-left coordinates.
    public static func captureRect(selection: CGRect, screen: CGRect) -> CGRect {
        let clipped = selection.standardized.intersection(screen)
        guard !clipped.isNull, clipped.width >= 2, clipped.height >= 2 else { return .zero }
        return CGRect(x: clipped.minX - screen.minX, y: screen.maxY - clipped.maxY,
                      width: clipped.width, height: clipped.height)
    }
}
