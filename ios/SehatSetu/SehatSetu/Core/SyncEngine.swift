import Foundation
import Observation

#if canImport(Supabase)
import Supabase
#endif

/// Flushes the offline queue when connectivity is restored.
/// Observes NetworkMonitor and automatically retries eligible sessions.
#if canImport(Supabase)
@Observable
@MainActor
final class SyncEngine {
    static let shared = SyncEngine()

    private let queue = OfflineQueueManager.shared
    private let network = NetworkMonitor.shared
    private let supabase = SupabaseManager.shared
    private let pipelineService = ConsultationPipelineService.shared

    var isFlushing = false

    private init() {
        Task { await observeConnectivity() }
    }

    // MARK: - Connectivity Observer

    private func observeConnectivity() async {
        var wasOffline = !network.isConnected
        while true {
            let isNowOnline = network.isConnected
            if isNowOnline && wasOffline {
                print("[SyncEngine] Connectivity restored — flushing queue")
                await flushQueue()
            }
            wasOffline = !isNowOnline
            try? await Task.sleep(nanoseconds: 3_000_000_000) // poll every 3s
        }
    }

    // MARK: - Manual Trigger

    func triggerSync() async {
        guard network.isConnected else {
            print("[SyncEngine] No network — sync deferred")
            return
        }
        await flushQueue()
    }

    // MARK: - Submit a single session immediately (used by Submit button)

    func submitNow(_ session: ConsultationSession, actorId: UUID) async -> Result<ProcessConsultationResponse, Error> {
        queue.markSyncing(id: session.id)
        return await uploadSession(session, actorId: actorId)
    }

    // MARK: - Queue flush

    private func flushQueue() async {
        guard !isFlushing else { return }
        isFlushing = true
        defer { isFlushing = false }

        let eligible = queue.sessionsEligibleForSync()
        guard !eligible.isEmpty else { return }
        print("[SyncEngine] Flushing \(eligible.count) sessions")

        // Get current actor id
        let actorId = await supabase.currentUserId

        for session in eligible {
            guard session.retryCount < 5 else {
                queue.markFailed(id: session.id, error: "Max retries exceeded")
                continue
            }
            queue.markSyncing(id: session.id)
            let backoff = UInt64(pow(2.0, Double(session.retryCount))) * 1_000_000_000
            if session.retryCount > 0 {
                try? await Task.sleep(nanoseconds: backoff)
            }

            let result = await uploadSession(session, actorId: actorId)
            switch result {
            case .success(let response):
                queue.markSynced(id: session.id, response: response)
                AuditLogger.log(
                    action: "source_consultation_synced",
                    actorId: actorId?.uuidString ?? "unknown",
                    entityId: response.consultation.id.uuidString,
                    entityType: "source_consultation"
                )
            case .failure(let error):
                queue.markFailed(id: session.id, error: error.localizedDescription)
                print("[SyncEngine] Failed to sync \(session.id): \(error)")
            }
        }
    }

    // MARK: - Core upload

    private func uploadSession(_ session: ConsultationSession, actorId: UUID?) async -> Result<ProcessConsultationResponse, Error> {
        do {
            let response = try await pipelineService.process(session: session)
            return .success(response)
        } catch {
            return .failure(error)
        }
    }
}
#else
@Observable
@MainActor
final class SyncEngine {
    static let shared = SyncEngine()

    private let queue = OfflineQueueManager.shared
    var isFlushing = false

    private init() {}

    func triggerSync() async {}

    func submitNow(_ session: ConsultationSession, actorId: UUID) async -> Result<ProcessConsultationResponse, Error> {
        queue.enqueue(session)
        return .failure(
            NSError(
                domain: "SupabaseMissing",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Supabase SDK is not integrated. Session saved locally."]
            )
        )
    }
}
#endif
