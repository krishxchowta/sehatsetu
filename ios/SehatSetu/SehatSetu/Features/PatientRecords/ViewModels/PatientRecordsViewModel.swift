import Foundation
import Observation

@Observable
@MainActor
final class PatientRecordsViewModel {
    private let service = PatientRecordService.shared

    var searchQuery: String = ""
    var patients: [Patient] = []
    var isLoading: Bool = false
    var errorMessage: String? = nil

    func loadInitialPatients() async {
        guard patients.isEmpty else { return }
        await loadRecentPatients()
    }

    func refresh() async {
        if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 {
            await search()
        } else {
            await loadRecentPatients()
        }
    }

    func search() async {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            await loadRecentPatients()
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            patients = try await service.searchPatients(query: trimmed)
        } catch {
            patients = []
            errorMessage = "Could not search patients: \(error.localizedDescription)"
        }
    }

    func loadRecentPatients() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            patients = try await service.fetchRecentPatients()
        } catch {
            patients = []
            errorMessage = "Could not load patient records: \(error.localizedDescription)"
        }
    }
}
