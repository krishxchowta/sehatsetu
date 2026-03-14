import Foundation

/// Manages the offline queue of pending consultation sessions using UserDefaults as a simple
/// JSON store. For a production app, replace with Core Data for robustness.
/// Sessions are stored as JSON, dequeued and synced by SyncEngine.
@Observable
@MainActor
final class OfflineQueueManager {
    static let shared = OfflineQueueManager()

    private let storageKey = "ss_offline_queue_v1"
    private(set) var pendingSessions: [ConsultationSession] = []

    private init() {
        loadFromDisk()
    }

    // MARK: - Enqueue

    func enqueue(_ session: ConsultationSession) {
        var mutableSession = session
        mutableSession.syncStatus = .local
        pendingSessions.append(mutableSession)
        saveToDisk()
        print("[OfflineQueue] Enqueued session \(session.id). Queue depth: \(pendingSessions.count)")
    }

    // MARK: - Update existing item

    func update(_ session: ConsultationSession) {
        if let idx = pendingSessions.firstIndex(where: { $0.id == session.id }) {
            pendingSessions[idx] = session
            saveToDisk()
        }
    }

    // MARK: - Mark synced and remove

    func markSynced(id: UUID, response: ProcessConsultationResponse) {
        if let idx = pendingSessions.firstIndex(where: { $0.id == id }) {
            pendingSessions[idx].syncStatus = .synced
            pendingSessions[idx].pipelineStage = .readyForReview
            pendingSessions[idx].remoteSourceConsultationId = response.sourceConsultationId ?? response.consultation.id
            pendingSessions[idx].sourceConsultationId = response.sourceConsultationId
            pendingSessions[idx].backendConsultationId = response.consultation.id
            pendingSessions[idx].patientAudioURL = response.patientAudioURL
            pendingSessions[idx].detectedLanguage = response.detectedLanguage
            saveToDisk()
            // Optionally remove synced items from queue after confirmation
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.pendingSessions.removeAll { $0.id == id && $0.syncStatus == .synced }
                self.saveToDisk()
            }
        }
    }

    func markFailed(id: UUID, error: String) {
        if let idx = pendingSessions.firstIndex(where: { $0.id == id }) {
            pendingSessions[idx].syncStatus = .failed
            pendingSessions[idx].pipelineStage = .failed
            pendingSessions[idx].retryCount += 1
            pendingSessions[idx].errorMessage = error
            pendingSessions[idx].lastSyncAttempt = Date()
            saveToDisk()
        }
    }

    func markSyncing(id: UUID) {
        if let idx = pendingSessions.firstIndex(where: { $0.id == id }) {
            pendingSessions[idx].syncStatus = .syncing
            pendingSessions[idx].pipelineStage = .retrying
            pendingSessions[idx].lastSyncAttempt = Date()
            saveToDisk()
        }
    }

    // MARK: - Queries

    var pendingCount: Int { pendingSessions.filter { $0.syncStatus == .local || $0.syncStatus == .failed }.count }
    var syncingCount: Int { pendingSessions.filter { $0.syncStatus == .syncing }.count }

    func sessionsEligibleForSync() -> [ConsultationSession] {
        pendingSessions.filter { session in
            session.syncStatus == .local || (session.syncStatus == .failed && session.canRetry)
        }
    }

    // MARK: - Persistence

    private func saveToDisk() {
        do {
            let data = try JSONEncoder().encode(pendingSessions)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            print("[OfflineQueue] Save failed: \(error)")
        }
    }

    private func loadFromDisk() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            pendingSessions = try JSONDecoder().decode([ConsultationSession].self, from: data)
            print("[OfflineQueue] Loaded \(pendingSessions.count) sessions from disk")
        } catch {
            print("[OfflineQueue] Load failed: \(error)")
        }
    }

    func clearAll() {
        pendingSessions = []
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
