import SwiftUI

struct PatientAudioPlayerBar: View {
    @Bindable var viewModel: ConsultationApprovalViewModel

    var body: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Doctor Audio Briefing", systemImage: "speaker.wave.2.fill")
                    .font(.headline)

                if let errorMessage = viewModel.playbackService.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Button {
                        viewModel.toggleAudioPlayback()
                    } label: {
                        Label(
                            viewModel.playbackService.isPlaying ? "Pause Audio" : "Play Audio",
                            systemImage: viewModel.playbackService.isPlaying ? "pause.circle.fill" : "play.circle.fill"
                        )
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color(hex: "1976D2"))
                        .clipShape(Capsule())
                    }

                    if viewModel.playbackService.isLoading {
                        ProgressView()
                    } else {
                        Text(viewModel.playbackService.currentSource == nil && viewModel.playbackService.currentFallbackText != nil
                             ? "Using iPhone speech playback for the English doctor-side summary until the generated server audio is available."
                             : "Replay the English doctor-side audio summary before you edit or approve the consultation.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }
            }
        }
    }
}
