import SwiftUI

struct PatientRecordsView: View {
    @State private var viewModel = PatientRecordsViewModel()
    @State private var selectedPatient: Patient? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                    .padding()

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }

                if viewModel.isLoading && viewModel.patients.isEmpty {
                    ProgressView("Loading patient records…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.patients.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "person.text.rectangle")
                            .font(.system(size: 42))
                            .foregroundStyle(Color(hex: "1976D2"))
                        Text(viewModel.searchQuery.isEmpty ? "No patients available yet." : "No patients found.")
                            .font(.headline)
                        Text(viewModel.searchQuery.isEmpty ? "Recent patient records will appear here." : "Try searching by name, internal ID, phone number, or ABHA.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(32)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(viewModel.patients) { patient in
                                PatientSummaryCard(patient: patient, compact: true)
                                    .onTapGesture {
                                        selectedPatient = patient
                                    }
                                    .padding(.horizontal)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Records")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.loadInitialPatients() }
            .onChange(of: viewModel.searchQuery) { _, _ in
                Task { await viewModel.search() }
            }
            .navigationDestination(item: $selectedPatient) { patient in
                PatientRecordDetailView(patient: patient)
            }
        }
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search patients or record history…", text: $viewModel.searchQuery)
                .autocorrectionDisabled()
            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.searchQuery = ""
                    Task { await viewModel.loadRecentPatients() }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
    }
}
