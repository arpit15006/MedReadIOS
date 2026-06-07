//
//  MedicineEditView.swift
//  MedRead
//
//  Manual edit of a saved medicine's fields. Lets users correct anything the
//  reader got wrong — important given OCR is never perfect.
//

import SwiftUI
import SwiftData

struct MedicineEditView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var medicine: Medicine
    @State private var hasExpiry: Bool
    @State private var expiryDate: Date

    init(medicine: Medicine) {
        self.medicine = medicine
        _hasExpiry = State(initialValue: medicine.expiry != nil)
        _expiryDate = State(initialValue: medicine.expiry ?? Date())
    }

    var body: some View {
        Form {
            Section(settings.t("field_name")) {
                TextField(settings.t("field_name"), text: $medicine.brandName)
                    .font(.appBody)
            }
            Section(settings.t("about_medicine")) {
                TextField(settings.t("field_salt"), text: $medicine.salt)
                TextField(settings.t("field_strength"), text: $medicine.strength)
                Picker(settings.t("field_form"), selection: $medicine.form) {
                    ForEach(MedicineForm.allCases, id: \.self) { form in
                        Text(settings.t(form.displayKey)).tag(form)
                    }
                }
            }
            Section(settings.t("field_expiry")) {
                Toggle(settings.t("has_expiry"), isOn: $hasExpiry)
                if hasExpiry {
                    DatePicker(settings.t("field_expiry"), selection: $expiryDate, displayedComponents: .date)
                }
            }
            Section(settings.t("more_details")) {
                TextField(settings.t("field_manufacturer"),
                          text: Binding(get: { medicine.manufacturer ?? "" }, set: { medicine.manufacturer = $0 }))
                TextField(settings.t("field_batch"),
                          text: Binding(get: { medicine.batch ?? "" }, set: { medicine.batch = $0 }))
                TextField(settings.t("field_notes"),
                          text: Binding(get: { medicine.notes ?? "" }, set: { medicine.notes = $0 }), axis: .vertical)
            }
        }
        .navigationTitle(settings.t("edit_medicine"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(settings.t("cancel")) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(settings.t("save")) { save() }
                    .disabled(medicine.brandName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        medicine.expiry = hasExpiry ? expiryDate : nil
        try? modelContext.save()
        Haptics.success()
        dismiss()
    }
}
