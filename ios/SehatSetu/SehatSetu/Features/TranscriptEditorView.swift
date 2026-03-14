import SwiftUI

struct TranscriptEditorView: View {
    @Binding var transcript: String
    @Binding var notes: String
    let liveTranscript: String

    @State private var showLiveTranscript = true

    var body: some View {
        SSCard {
            VStack(alignment: .leading, spacing: 16) {
                Label("Transcript & Notes", systemImage: "doc.text.fill")
                    .font(.headline)

                // Live transcript playback (if audio is running)
                if !liveTranscript.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Circle()
                                .fill(Color(hex: "D32F2F"))
                                .frame(width: 8, height: 8)
                            Text("Live Transcription")
                                .font(.caption.bold())
                                .foregroundStyle(Color(hex: "D32F2F"))
                            Spacer()
                            Button("Use This") {
                                transcript = liveTranscript
                            }
                            .font(.caption)
                            .foregroundStyle(Color(hex: "1976D2"))
                        }
                        Text(liveTranscript)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .padding(10)
                            .background(Color(hex: "D32F2F").opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }

                // Raw transcript field
                VStack(alignment: .leading, spacing: 4) {
                    Text("Raw Transcript")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    TextEditor(text: $transcript)
                        .frame(minHeight: 80, maxHeight: 160)
                        .padding(10)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .font(.subheadline)
                        .overlay(
                            Group {
                                if transcript.isEmpty {
                                    Text("Paste or type raw consultation transcript…")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .padding(14)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                        .allowsHitTesting(false)
                                }
                            }
                        )
                }

                // Notes field
                VStack(alignment: .leading, spacing: 4) {
                    Text("Additional Notes")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    TextEditor(text: $notes)
                        .frame(minHeight: 60, maxHeight: 100)
                        .padding(10)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .font(.subheadline)
                        .overlay(
                            Group {
                                if notes.isEmpty {
                                    Text("Any additional clinical observations…")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .padding(14)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                        .allowsHitTesting(false)
                                }
                            }
                        )
                }

                // Character counts
                HStack {
                    Text("\(transcript.count + notes.count) chars")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !transcript.isEmpty || !notes.isEmpty {
                        Button("Clear All") {
                            transcript = ""
                            notes = ""
                        }
                        .font(.caption)
                        .foregroundStyle(.red)
                    }
                }
            }
        }
    }
}
