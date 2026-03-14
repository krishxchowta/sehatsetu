import AVFoundation
import Foundation
import Observation

@Observable
@MainActor
final class AudioCaptureManager: NSObject, AVAudioRecorderDelegate {
    enum RecordingState { case idle, recording, paused, stopped }

    var recordingState: RecordingState = .idle
    var liveTranscript: String = ""
    var audioLevel: Float = 0.0
    var permissionError: String? = nil
    var elapsedSeconds: Int = 0
    var recordedFileURL: URL? = nil

    @ObservationIgnored
    private var recorder: AVAudioRecorder?
    @ObservationIgnored
    private var meterTimer: Timer?

    private var microphonePermissionGranted = false
    private var accumulatedElapsedSeconds = 0
    func requestPermissions(consultationLanguage _: String) async -> Bool {
        permissionError = nil

        let micStatus = await AVAudioApplication.requestRecordPermission()
        microphonePermissionGranted = micStatus
        guard micStatus else {
            permissionError = "Microphone access is required to capture consultations."
            return false
        }

        return true
    }

    func startRecording(outputURL: URL) throws {
        guard recordingState == .idle || recordingState == .stopped || recordingState == .paused else { return }
        guard microphonePermissionGranted else {
            throw NSError(
                domain: "AudioCaptureManager",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Microphone permission is required."]
            )
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
        ]

        recordedFileURL = outputURL
        recorder = try AVAudioRecorder(url: outputURL, settings: settings)
        recorder?.delegate = self
        recorder?.isMeteringEnabled = true
        recorder?.prepareToRecord()

        liveTranscript = ""
        audioLevel = 0.0
        if recordingState != .paused {
            elapsedSeconds = 0
            accumulatedElapsedSeconds = 0
        }

        guard recorder?.record() == true else {
            throw NSError(
                domain: "AudioCaptureManager",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "The recorder could not start capturing audio."]
            )
        }

        recordingState = .recording
        startMetering()
    }

    func pauseRecording() {
        guard recordingState == .recording else { return }
        if let recorder {
            accumulatedElapsedSeconds = Int((Double(accumulatedElapsedSeconds) + recorder.currentTime).rounded(.down))
            elapsedSeconds = accumulatedElapsedSeconds
        }
        recorder?.stop()
        recorder = nil
        recordingState = .paused
        stopMetering()
        audioLevel = 0.0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func resumeRecording(outputURL: URL) throws {
        try startRecording(outputURL: outputURL)
    }

    func stopRecording() {
        guard recordingState == .recording || recordingState == .paused else { return }
        if let recorder {
            accumulatedElapsedSeconds = Int((Double(accumulatedElapsedSeconds) + recorder.currentTime).rounded(.down))
            elapsedSeconds = accumulatedElapsedSeconds
        }
        recorder?.stop()
        recorder = nil
        recordingState = .stopped
        stopMetering()
        audioLevel = 0.0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    var elapsedFormatted: String {
        let mins = elapsedSeconds / 60
        let secs = elapsedSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func startMetering() {
        stopMetering()
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let recorder = self.recorder else { return }
                recorder.updateMeters()
                let averagePower = recorder.averagePower(forChannel: 0)
                let normalizedPower = max(0, min(1, (averagePower + 50) / 50))
                self.audioLevel = normalizedPower
                self.elapsedSeconds = self.accumulatedElapsedSeconds + Int(recorder.currentTime.rounded(.down))
            }
        }
    }

    private func stopMetering() {
        meterTimer?.invalidate()
        meterTimer = nil
    }
}
