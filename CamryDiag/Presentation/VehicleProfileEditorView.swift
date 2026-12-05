import SwiftUI
import UIKit

struct VehicleProfileEditorView: View {
    @ObservedObject var profileViewModel: VehicleProfileViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Обязательные поля") {
                    textField(
                        "Название",
                        text: $profileViewModel.editorDraft.displayName,
                        field: .displayName
                    )
                    textField(
                        "Марка",
                        text: $profileViewModel.editorDraft.make,
                        field: .make
                    )
                    textField(
                        "Модель",
                        text: $profileViewModel.editorDraft.model,
                        field: .model
                    )
                    textField(
                        "Поколение",
                        text: $profileViewModel.editorDraft.generation,
                        field: .generation
                    )
                    textField(
                        "Год модели",
                        text: $profileViewModel.editorDraft.modelYearText,
                        field: .modelYear,
                        keyboardType: .numberPad
                    )
                    textField(
                        "Код двигателя",
                        text: $profileViewModel.editorDraft.engineCode,
                        field: .engineCode
                    )
                    textField(
                        "Объём двигателя, л",
                        text: $profileViewModel.editorDraft.displacementText,
                        field: .displacementLiters,
                        keyboardType: .decimalPad
                    )
                }

                Section("Необязательные поля") {
                    textField(
                        "Рынок",
                        text: $profileViewModel.editorDraft.market,
                        field: .market
                    )
                    textField(
                        "Комплектация",
                        text: $profileViewModel.editorDraft.trim,
                        field: .trim
                    )
                    textField(
                        "VIN",
                        text: $profileViewModel.editorDraft.vin,
                        field: .vin,
                        keyboardType: .asciiCapable,
                        capitalization: .characters,
                        disablesAutocorrection: true
                    )
                }

                if let saveError = profileViewModel.saveError {
                    Section {
                        Label(saveError, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(
                profileViewModel.isEditingExistingProfile
                    ? "Редактировать автомобиль"
                    : "Новый автомобиль"
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        profileViewModel.dismissEditor()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        profileViewModel.saveEditorDraft()
                    }
                }
            }
        }
    }

    private func textField(
        _ title: String,
        text: Binding<String>,
        field: VehicleProfileDraftField,
        keyboardType: UIKeyboardType = .default,
        capitalization: TextInputAutocapitalization = .sentences,
        disablesAutocorrection: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(
                title,
                text: Binding(
                    get: { text.wrappedValue },
                    set: { newValue in
                        text.wrappedValue = newValue
                        profileViewModel.clearEditorError(for: field)
                    }
                )
            )
            .keyboardType(keyboardType)
            .textInputAutocapitalization(capitalization)
            .autocorrectionDisabled(disablesAutocorrection)
            if let error = profileViewModel.editorError(for: field) {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
