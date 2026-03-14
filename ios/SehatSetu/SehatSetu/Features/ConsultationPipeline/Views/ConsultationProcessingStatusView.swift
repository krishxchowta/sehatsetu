import SwiftUI

struct ConsultationProcessingStatusView: View {
    let viewModel: ConsultationProcessingViewModel

    private let orderedStages: [ConsultationPipelineStage] = [
        .uploadingAudio,
        .transcribing,
        .extracting,
        .savingConsultation,
        .generatingPatientAudio,
        .readyForReview
    ]

    var body: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Processing Status", systemImage: "waveform.badge.magnifyingglass")
                        .font(.headline)
                    Spacer()
                    SSBadge(label: viewModel.stage.title, color: badgeColor(for: viewModel.stage))
                }

                Text(viewModel.stage.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(spacing: 10) {
                    ForEach(orderedStages, id: \.self) { stage in
                        HStack(spacing: 10) {
                            Image(systemName: icon(for: stage))
                                .foregroundStyle(iconColor(for: stage))
                            Text(stage.title)
                                .font(.subheadline.weight(stage == viewModel.stage ? .semibold : .regular))
                            Spacer()
                        }
                    }
                }

                if let pipelineNote = viewModel.pipelineNote, !pipelineNote.isEmpty {
                    Text(pipelineNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func badgeColor(for stage: ConsultationPipelineStage) -> Color {
        switch stage {
        case .readyForReview:
            return .green
        case .offlineQueued:
            return .blue
        case .failed:
            return .red
        default:
            return .orange
        }
    }

    private func icon(for stage: ConsultationPipelineStage) -> String {
        if stage == viewModel.stage {
            return stage == .readyForReview ? "checkmark.circle.fill" : "clock.badge.fill"
        }
        if orderedStages.firstIndex(of: stage, default: 0) < orderedStages.firstIndex(of: viewModel.stage, default: 0) {
            return "checkmark.circle.fill"
        }
        return "circle"
    }

    private func iconColor(for stage: ConsultationPipelineStage) -> Color {
        if stage == viewModel.stage {
            return stage == .failed ? .red : Color(hex: "1976D2")
        }
        if orderedStages.firstIndex(of: stage, default: 0) < orderedStages.firstIndex(of: viewModel.stage, default: 0) {
            return .green
        }
        return .secondary
    }
}

private extension Array where Element: Equatable {
    func firstIndex(of element: Element, default defaultValue: Int) -> Int {
        firstIndex(of: element) ?? defaultValue
    }
}
