import Foundation

@MainActor
final class RealtimeQueueListener {
    static let shared = RealtimeQueueListener()

    private let realtime = RealtimeManager.shared

    private init() {}

    func startListening(sourceConsultationId: UUID?, consultationId: UUID?) async {
        if let sourceConsultationId {
            await realtime.subscribeToSourceConsultation(id: sourceConsultationId)
        }
        if let consultationId {
            await realtime.subscribeToConsultation(id: consultationId)
            await realtime.subscribeToQueueUpdates(consultationId: consultationId)
        }
    }
}
