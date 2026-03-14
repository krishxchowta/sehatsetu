import Foundation

@MainActor
final class AudioUploadService {
    static let shared = AudioUploadService()

    private let apiClient = BackendAPIClient.shared

    private init() {}

    func transcribeAudioFile(at fileURL: URL, sourceLanguage: String) async throws -> TranscribeAudioResponse {
        try await transcribeAudioFileBackground(at: fileURL, sourceLanguage: sourceLanguage)
    }

    /// Non-isolated variant — safe to call from `Task.detached` without blocking the MainActor.
    nonisolated func transcribeAudioFileBackground(at fileURL: URL, sourceLanguage: String) async throws -> TranscribeAudioResponse {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw BackendAPIError.invalidFile
        }

        // Read file on the calling (background) thread — does NOT block MainActor
        let audioData = try Data(contentsOf: fileURL)
        let filename = fileURL.lastPathComponent
        let mime = mimeTypeFor(fileURL)

        var parts: [MultipartPart] = [
            MultipartPart(name: "audio", filename: filename, mimeType: mime, data: audioData)
        ]

        if let languageCode = normalizedLanguageCode(for: sourceLanguage), !languageCode.isEmpty {
            parts.append(MultipartPart(name: "language_code", text: languageCode))
        }

        return try await apiClient.postMultipart(path: "/api/transcribe", parts: parts)
    }

    func processConsultation(for session: ConsultationSession) async throws -> ProcessConsultationResponse {
        guard let recordingFilePath = session.recordingFilePath else {
            throw BackendAPIError.invalidFile
        }

        let fileURL = URL(fileURLWithPath: recordingFilePath)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw BackendAPIError.invalidFile
        }

        let audioData = try Data(contentsOf: fileURL)
        let audioMimeType = mimeTypeFor(fileURL)
        var parts: [MultipartPart] = [
            MultipartPart(name: "audio", filename: fileURL.lastPathComponent, mimeType: audioMimeType, data: audioData),
            MultipartPart(name: "patient_id", text: session.patientId.uuidString),
        ]

        if let languageCode = normalizedLanguageCode(for: session.sourceLanguage) {
            parts.append(MultipartPart(name: "language_code", text: languageCode))
        }
        if let summaryLanguageCode = normalizedLanguageCode(for: session.doctorLanguage) {
            parts.append(MultipartPart(name: "summary_language", text: summaryLanguageCode))
        }

        let fallbackTranscript = session.effectiveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !fallbackTranscript.isEmpty {
            parts.append(MultipartPart(name: "fallback_transcript", text: fallbackTranscript))
        }

        return try await apiClient.postMultipart(path: "/api/processConsultation", parts: parts)
    }

    private nonisolated func mimeTypeFor(_ fileURL: URL) -> String {
        switch fileURL.pathExtension.lowercased() {
        case "m4a":  return "audio/m4a"
        case "wav":  return "audio/wav"
        case "mp3":  return "audio/mpeg"
        case "caf":  return "audio/x-caf"
        default:     return "application/octet-stream"
        }
    }

    private func mimeType(for fileURL: URL) -> String { mimeTypeFor(fileURL) }

    private nonisolated func normalizedLanguageCode(for language: String) -> String? {
        let map: [String: String] = [
            "English": "en-IN",
            "Hindi": "hi-IN",
            "Tamil": "ta-IN",
            "Bengali": "bn-IN",
            "Telugu": "te-IN",
            "Marathi": "mr-IN",
            "Gujarati": "gu-IN",
            "Kannada": "kn-IN",
            "Malayalam": "ml-IN",
            "Odia": "or-IN",
            "Punjabi": "pa-IN",
            "Urdu": "ur-IN",
            // Tulu is not consistently exposed as a supported STT/TTS provider code.
            // Leaving the hint empty gives the backend room to auto-detect or fall back safely.
            "Tulu": ""
        ]
        guard let code = map[language], !code.isEmpty else {
            return language == "English" ? "en-IN" : nil
        }
        return code
    }
}
