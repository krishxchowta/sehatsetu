import SwiftUI

/// Animated audio waveform — shows a bar chart that pulses with audio level.
struct WaveformView: View {
    var level: Float = 0.0       // 0.0 to 1.0
    var isActive: Bool = false

    private let barCount = 20
    @State private var phases: [Double] = []

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<barCount, id: \.self) { i in
                    Capsule()
                        .fill(barColor(index: i))
                        .frame(
                            width: (geo.size.width - CGFloat(barCount - 1) * 3) / CGFloat(barCount),
                            height: barHeight(index: i, total: geo.size.height)
                        )
                        .animation(
                            .easeInOut(duration: 0.15).delay(Double(i) * 0.01),
                            value: level
                        )
                }
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            phases = (0..<barCount).map { i in Double(i) / Double(barCount) * .pi * 2 }
        }
    }

    private func barHeight(index: Int, total: CGFloat) -> CGFloat {
        guard isActive else {
            // Idle: flat line
            return total * 0.08
        }
        // Sinusoidal variation with audio level influence
        let base = 0.08
        let variation = Double(level) * 0.8
        let wave = sin(phases[index] + Double(level) * 10) * variation
        let height = (base + abs(wave)) * Double(total)
        return CGFloat(max(4, height))
    }

    private func barColor(index: Int) -> Color {
        if !isActive {
            return Color(.systemGray4)
        }
        let intensity = Double(index) / Double(barCount)
        return Color(
            hue: 0.58 - intensity * 0.08, // Blue to indigo range
            saturation: 0.7 + Double(level) * 0.3,
            brightness: 0.7 + Double(level) * 0.2
        )
    }
}

#Preview("WaveformView") {
    VStack(spacing: 24) {
        WaveformView(level: 0, isActive: false)
            .frame(height: 48)
        WaveformView(level: 0.5, isActive: true)
            .frame(height: 48)
        WaveformView(level: 0.9, isActive: true)
            .frame(height: 48)
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}
