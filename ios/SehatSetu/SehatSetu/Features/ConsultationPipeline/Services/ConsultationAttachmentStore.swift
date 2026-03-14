import AVFoundation
import Foundation

@MainActor
final class ConsultationAttachmentStore {
    static let shared = ConsultationAttachmentStore()

    private let directoryURL: URL

    private init() {
        directoryURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appending(path: "ConsultationAudio", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    func makeRecordingURL(for sessionId: UUID) throws -> URL {
        let url = directoryURL.appending(path: "\(sessionId.uuidString).wav")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        return url
    }

    func makeRecordingSegmentURL(for sessionId: UUID, segmentIndex: Int) throws -> URL {
        let url = directoryURL.appending(path: "\(sessionId.uuidString)-segment-\(segmentIndex).wav")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        return url
    }

    func makeMergedRecordingURL(for sessionId: UUID) throws -> URL {
        try makeRecordingURL(for: sessionId)
    }

    func fileURL(for path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path)
    }

    func removeRecording(at path: String?) {
        guard let path, !path.isEmpty else { return }
        try? FileManager.default.removeItem(atPath: path)
    }

    func mergeRecordings(at paths: [String], into outputURL: URL) async throws {
        let validURLs = paths
            .filter { FileManager.default.fileExists(atPath: $0) }
            .map(URL.init(fileURLWithPath:))

        guard !validURLs.isEmpty else {
            throw NSError(
                domain: "ConsultationAttachmentStore",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No recorded audio segments were found to merge."]
            )
        }

        if validURLs.count == 1, let onlyURL = validURLs.first {
            if FileManager.default.fileExists(atPath: outputURL.path) {
                try FileManager.default.removeItem(at: outputURL)
            }
            try FileManager.default.copyItem(at: onlyURL, to: outputURL)
            return
        }

        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        let firstInput = try AVAudioFile(forReading: validURLs[0])
        let outputFile = try AVAudioFile(
            forWriting: outputURL,
            settings: firstInput.processingFormat.settings,
            commonFormat: firstInput.processingFormat.commonFormat,
            interleaved: firstInput.processingFormat.isInterleaved
        )

        try appendAudio(from: firstInput, to: outputFile)

        for url in validURLs.dropFirst() {
            let input = try AVAudioFile(forReading: url)
            try appendAudio(from: input, to: outputFile)
        }
    }

    private func appendAudio(from input: AVAudioFile, to output: AVAudioFile) throws {
        let format = input.processingFormat
        let capacity = AVAudioFrameCount(max(1024, min(input.length, 8192)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
            throw NSError(
                domain: "ConsultationAttachmentStore",
                code: 5,
                userInfo: [NSLocalizedDescriptionKey: "Could not create an audio buffer for merging."]
            )
        }

        while true {
            try input.read(into: buffer)
            if buffer.frameLength == 0 {
                break
            }
            try output.write(from: buffer)
            buffer.frameLength = 0
        }
    }
}
