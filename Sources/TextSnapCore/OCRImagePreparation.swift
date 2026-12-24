import CoreGraphics
import Foundation

public enum TextRecognitionError: LocalizedError {
    case invalidImage
    case preparationFailed
    case recognitionFailed

    public var errorDescription: String? {
        switch self {
        case .invalidImage: return "This image is empty. Select a larger area of text."
        case .preparationFailed: return "This image could not be prepared for text recognition. Try a smaller selection."
        case .recognitionFailed: return "Text recognition could not read this image. Try selecting a slightly larger area or a clearer image."
        }
    }
}

public enum OCRImagePreparation {
    public static func prepare(_ image: CGImage) throws -> CGImage {
        guard image.width > 0, image.height > 0 else { throw TextRecognitionError.invalidImage }
        let border = 16
        let maximum = 4096
        let scale = min(1, Double(maximum - border * 2) / Double(max(image.width, image.height)))
        let contentWidth = max(1, Int((Double(image.width) * scale).rounded()))
        let contentHeight = max(1, Int((Double(image.height) * scale).rounded()))
        let width = max(64, contentWidth + border * 2)
        let height = max(64, contentHeight + border * 2)
        // Vision receives a bounded, opaque 8-bit sRGB image even when the source is
        // HDR, grayscale, transparent, or a very thin selection.
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw TextRecognitionError.preparationFailed
        }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (width - contentWidth) / 2, y: (height - contentHeight) / 2,
                                       width: contentWidth, height: contentHeight))
        guard let result = context.makeImage() else { throw TextRecognitionError.preparationFailed }
        return result
    }
}
