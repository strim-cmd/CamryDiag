import Foundation
import Combine

enum VehicleProfileState: Equatable, Sendable {
    case loading
    case empty
    case loaded(VehicleProfile)
    case failed(String)
}

@MainActor
final class VehicleProfileViewModel: ObservableObject {
    @Published private(set) var state: VehicleProfileState = .loading
    @Published private(set) var saveError: String?
    @Published private(set) var editorFieldErrors: [VehicleProfileDraftField: String] = [:]
    @Published var isEditorPresented = false
    @Published var editorDraft = VehicleProfileDraft()

    private let useCase: VehicleProfileUseCaseProtocol
    private let now: () -> Date
    private var loadAttempted = false

    init(
        useCase: VehicleProfileUseCaseProtocol,
        now: @escaping () -> Date = { Date() }
    ) {
        self.useCase = useCase
        self.now = now
    }

    func presentCreateEditor() {
        guard case .empty = state else { return }
        editorDraft = VehicleProfileDraft()
        editorFieldErrors = [:]
        saveError = nil
        isEditorPresented = true
    }

    func dismissEditor() {
        isEditorPresented = false
        editorFieldErrors = [:]
        saveError = nil
    }

    @discardableResult
    func saveEditorDraft() -> Bool {
        guard case .empty = state else { return false }
        guard isEditorPresented else { return false }

        editorFieldErrors = [:]
        saveError = nil

        let profile: VehicleProfile
        do {
            profile = try editorDraft.makeProfile(updatedAt: now())
        } catch let error as VehicleProfileDraftError {
            editorFieldErrors[error.field] = error.errorDescription
                ?? "Проверьте значение поля."
            return false
        } catch {
            saveError = saveErrorMessage(for: error)
            return false
        }

        save(profile)
        guard saveError == nil else { return false }
        isEditorPresented = false
        return true
    }

    func editorError(for field: VehicleProfileDraftField) -> String? {
        editorFieldErrors[field]
    }

    func clearEditorError(for field: VehicleProfileDraftField) {
        editorFieldErrors[field] = nil
    }

    func loadIfNeeded() {
        guard !loadAttempted else { return }
        loadAttempted = true
        load()
    }

    func reload() {
        loadAttempted = true
        load()
    }

    func save(_ profile: VehicleProfile) {
        saveError = nil
        do {
            try useCase.save(profile)
            state = .loaded(profile)
        } catch {
            saveError = saveErrorMessage(for: error)
        }
    }

    private func load() {
        state = .loading
        do {
            let profile = try useCase.load()
            saveError = nil
            if let profile {
                state = .loaded(profile)
            } else {
                state = .empty
            }
        } catch {
            state = .failed(loadErrorMessage(for: error))
        }
    }

    private func loadErrorMessage(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return "Не удалось загрузить профиль автомобиля."
    }

    private func saveErrorMessage(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return "Не удалось сохранить профиль автомобиля."
    }
}
