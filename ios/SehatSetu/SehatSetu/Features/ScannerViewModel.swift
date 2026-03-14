import Foundation

enum PatientScanSource: String, Hashable {
    case qrCode = "QR Code"
    case barcode = "Barcode"
    case printedText = "Printed Text"

    var badgeLabel: String { rawValue }
}

struct PatientScanCandidate: Identifiable, Hashable {
    let rawValue: String
    let normalizedValue: String
    let source: PatientScanSource
    let confidence: Double

    var id: String { "\(source.rawValue)-\(normalizedValue)" }
}
