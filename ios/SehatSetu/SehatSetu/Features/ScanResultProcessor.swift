import Foundation
import Vision
import VisionKit

enum ScanResultProcessor {
    private static let idPatterns: [String] = [
        #"SS[-\s]?[A-Z0-9]{3,}"#,
        #"\b\d{14}\b"#,
        #"\b\d{10}\b"#
    ]

    static func candidate(from item: RecognizedItem) -> PatientScanCandidate? {
        switch item {
        case .barcode(let barcode):
            let source: PatientScanSource = barcode.observation.symbology == .qr ? .qrCode : .barcode
            return candidate(from: barcode.payloadStringValue ?? "", source: source, preferredConfidence: 0.98)
        case .text(let text):
            return candidate(from: text.transcript, source: .printedText, preferredConfidence: 0.72)
        @unknown default:
            return nil
        }
    }

    static func candidate(
        from rawValue: String,
        source: PatientScanSource,
        preferredConfidence: Double? = nil
    ) -> PatientScanCandidate? {
        let trimmed = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")

        guard !trimmed.isEmpty else { return nil }

        if let exactMatch = strongestMatch(in: trimmed) {
            return PatientScanCandidate(
                rawValue: trimmed,
                normalizedValue: normalize(exactMatch),
                source: source,
                confidence: preferredConfidence ?? 0.9
            )
        }

        let normalized = normalize(trimmed)
        guard normalized.count >= 4 else { return nil }

        return PatientScanCandidate(
            rawValue: trimmed,
            normalizedValue: normalized,
            source: source,
            confidence: preferredConfidence ?? 0.55
        )
    }

    private static func strongestMatch(in value: String) -> String? {
        let nsValue = value as NSString

        for pattern in idPatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                continue
            }

            let matches = regex.matches(in: value, range: NSRange(location: 0, length: nsValue.length))
            if let match = matches.first {
                return nsValue.substring(with: match.range)
            }
        }

        return nil
    }

    private static func normalize(_ value: String) -> String {
        let uppercased = value.uppercased()
        let components = uppercased.components(separatedBy: CharacterSet.alphanumerics.inverted)
        return components.joined(separator: "-").replacingOccurrences(of: "--", with: "-")
    }
}
