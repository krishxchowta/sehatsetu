import SwiftUI

struct PrescriptionComposerSheet: View {
    let patients: [Patient]
    let initialPatient: Patient?
    let submitAction: @MainActor (Patient, [PrescriptionDraftItem]) async -> Bool
    let statusMessage: String?

    @Environment(\.dismiss) private var dismiss
    @State private var selectedPatientId: UUID? = nil
    @State private var items: [PrescriptionDraftItem] = [PrescriptionDraftItem()]
    @State private var isSubmitting = false

    private var selectedPatient: Patient? {
        if let selectedPatientId {
            return patients.first(where: { $0.id == selectedPatientId })
        }
        return initialPatient ?? patients.first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Create a pharmacy order similar to the web prescription modal. Select the patient, add medication items, and send it into the pharmacy workflow.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    patientSelector

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Medication Items")
                                .font(.headline)
                            Spacer()
                            Button {
                                items.append(PrescriptionDraftItem())
                            } label: {
                                Label("Add Item", systemImage: "plus.circle.fill")
                            }
                            .font(.subheadline.weight(.semibold))
                        }

                        ForEach(Array(items.enumerated()), id: \.element.id) { index, _ in
                            medicationCard(index: index)
                        }
                    }

                    if let statusMessage, !statusMessage.isEmpty {
                        Text(statusMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(statusMessage.lowercased().contains("could not") ? .red : .green)
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Issue Prescription")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await submit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("Send")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(isSubmitting || selectedPatient == nil)
                }
            }
        }
    }

    private var patientSelector: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Patient")
                .font(.headline)

            Picker("Patient", selection: Binding(
                get: { selectedPatientId ?? initialPatient?.id ?? patients.first?.id },
                set: { selectedPatientId = $0 }
            )) {
                ForEach(patients) { patient in
                    Text("\(patient.fullName) · \(patient.displayId)")
                        .tag(Optional(patient.id))
                }
            }
            .pickerStyle(.menu)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func medicationCard(index: Int) -> some View {
        let item = $items[index]

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Medication \(index + 1)")
                    .font(.subheadline.bold())
                Spacer()
                if items.count > 1 {
                    Button(role: .destructive) {
                        items.remove(at: index)
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }

            Group {
                TextField("Medication name", text: item.medicationName)
                TextField("Dosage", text: item.dosage)
                TextField("Frequency", text: item.frequency)
                TextField("Duration", text: item.duration)
                TextField("Instructions (optional)", text: item.instructions, axis: .vertical)
                    .lineLimit(2...4)
            }
            .textFieldStyle(.roundedBorder)
        }
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func submit() async {
        guard let patient = selectedPatient else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        let succeeded = await submitAction(patient, items)
        if succeeded {
            dismiss()
        }
    }
}
