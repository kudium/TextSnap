import Foundation

public enum RecognitionLanguages {
    public static func compatibleLanguage(preferred: [String]) -> String {
        let latin = ["en": "en-US", "fr": "fr-FR", "it": "it-IT", "de": "de-DE", "es": "es-ES", "pt": "pt-BR"]
        for language in preferred {
            let normalized = language.replacingOccurrences(of: "_", with: "-").lowercased()
            let parts = normalized.split(separator: "-")
            guard let base = parts.first else { continue }
            if base == "zh" {
                return parts.contains("hant") || parts.contains("tw") || parts.contains("hk") || parts.contains("mo") ? "zh-Hant" : "zh-Hans"
            }
            if let match = latin[String(base)] { return match }
        }
        return "en-US"
    }
}
