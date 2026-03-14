import AVFoundation
import Foundation
import Observation

@Observable
@MainActor
final class TTSPlaybackService {
    var isLoading = false
    var isPlaying = false
    var errorMessage: String? = nil
    private(set) var currentSource: String? = nil
    private(set) var currentFallbackText: String? = nil
    private(set) var fallbackLanguageCode: String = "en-IN"

    @ObservationIgnored
    private var player: AVPlayer?
    @ObservationIgnored
    private var tempFileURL: URL?
    @ObservationIgnored
    private var endObserver: NSObjectProtocol?
    @ObservationIgnored
    private let speechSynthesizer = AVSpeechSynthesizer()
    @ObservationIgnored
    private let speechDelegate = SynthDelegate()

    init() {
        speechDelegate.onPlaybackChanged = { [weak self] isPlaying in
            Task { @MainActor [weak self] in
                self?.isPlaying = isPlaying
            }
        }
        speechSynthesizer.delegate = speechDelegate
    }

    func prepare(
        urlString: String?,
        fallbackText: String? = nil,
        fallbackLanguageCode: String = "en-IN"
    ) async {
        stop()
        errorMessage = nil
        currentSource = urlString
        currentFallbackText = fallbackText?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.fallbackLanguageCode = fallbackLanguageCode

        guard let urlString, !urlString.isEmpty else {
            if currentFallbackText != nil {
                errorMessage = "Server audio is not available yet. iPhone speech playback will be used."
            } else {
                errorMessage = "Patient explanation audio is not available yet."
            }
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let sourceURL = try resolvedURL(from: urlString)
            let playerItem = AVPlayerItem(url: sourceURL)
            player = AVPlayer(playerItem: playerItem)
            endObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: playerItem,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.isPlaying = false
                    self?.player?.seek(to: .zero)
                }
            }
        } catch {
            player = nil
            if currentFallbackText != nil {
                currentSource = nil
                errorMessage = "Could not load generated audio. iPhone speech playback will be used instead."
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    func togglePlayback() {
        if let player {
            if isPlaying {
                player.pause()
                isPlaying = false
            } else {
                player.play()
                isPlaying = true
            }
            return
        }

        guard let currentFallbackText, !currentFallbackText.isEmpty else { return }

        if speechSynthesizer.isSpeaking || speechSynthesizer.isPaused {
            speechSynthesizer.stopSpeaking(at: .immediate)
            isPlaying = false
            return
        }

        let utterance = AVSpeechUtterance(string: currentFallbackText)
        utterance.rate = 0.43
        utterance.voice = AVSpeechSynthesisVoice(language: fallbackLanguageCode)
            ?? AVSpeechSynthesisVoice(language: "en-IN")
            ?? AVSpeechSynthesisVoice(language: "en-US")
        speechSynthesizer.speak(utterance)
        isPlaying = true
    }

    func stop() {
        player?.pause()
        player = nil
        if speechSynthesizer.isSpeaking || speechSynthesizer.isPaused {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        isPlaying = false
        if let tempFileURL {
            try? FileManager.default.removeItem(at: tempFileURL)
            self.tempFileURL = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    private func resolvedURL(from source: String) throws -> URL {
        if source.hasPrefix("data:audio") {
            guard let commaIndex = source.firstIndex(of: ",") else {
                throw BackendAPIError.invalidResponse
            }
            let encoded = String(source[source.index(after: commaIndex)...])
            guard let data = Data(base64Encoded: encoded) else {
                throw BackendAPIError.invalidResponse
            }
            let tempURL = FileManager.default.temporaryDirectory.appending(path: "patient-explanation-\(UUID().uuidString).mp3")
            try data.write(to: tempURL, options: .atomic)
            tempFileURL = tempURL
            return tempURL
        }

        guard let url = URL(string: source) else {
            throw BackendAPIError.invalidResponse
        }
        return url
    }

    private final class SynthDelegate: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
        nonisolated(unsafe) var onPlaybackChanged: ((Bool) -> Void)?

        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
            onPlaybackChanged?(true)
        }

        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
            onPlaybackChanged?(false)
        }

        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
            onPlaybackChanged?(false)
        }
    }
}
