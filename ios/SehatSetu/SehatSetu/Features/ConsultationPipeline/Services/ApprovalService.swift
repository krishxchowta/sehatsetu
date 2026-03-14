import Foundation

@MainActor
final class ApprovalService {
    static let shared = ApprovalService()

    private let apiClient = BackendAPIClient.shared

    private init() {}

    func approve(consultationId: UUID) async throws -> ApproveConsultationResponse {
        try await apiClient.postEmpty(path: "/api/approve/\(consultationId.uuidString)")
    }
}
