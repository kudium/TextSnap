import AppKit

public enum ClipboardError: LocalizedError {
    case emptyText
    case writeFailed
    public var errorDescription: String? {
        switch self {
        case .emptyText: return "No text was found. Try selecting a larger area or clearer text."
        case .writeFailed: return "The text could not be copied to the clipboard. Try again."
        }
    }
}

@MainActor
public enum ClipboardWriter {
    public static func copy(_ text: String, to pasteboard: NSPasteboard = .general) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ClipboardError.emptyText }
        pasteboard.clearContents()
        guard pasteboard.setString(text, forType: .string) else { throw ClipboardError.writeFailed }
    }
}
