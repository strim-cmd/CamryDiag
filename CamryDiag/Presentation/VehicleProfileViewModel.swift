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
    @Published private(set) var deleteError: String?
    @Published private(set) var isDeleting = false
    @Published var isDeleteConfirmationPresented = false
    @Published private(set) var editorFieldErrors: [VehicleProfileDraftField: String] = [:]
    @Published var isEditorPresented = false
    @Published var editorDraft = VehicleProfileDraft()

    private enum EditorMode {
        case create
        case edit(VehicleProfile)
    }

    private let useCase: VehicleProfileUseCaseProtocol
    private let now: () -> Date
    private var loadAttempted = false
    private var editorMode: EditorMode?

    var isEditingExistingProfile: Bool {
        guard case .some(.edit) = editorMode else { return false }
        return true
    }

    init(
        useCase: VehicleProfileUseCaseProtocol,
        now: @escaping () -> Date = { Date() }
    ) {
        self.useCase = useCase
        self.now = now
    }

    func presentCreateEditor() {
        guard case .empty = state else { return }
        editorMode = .create
        editorDraft = VehicleProfileDraft()
        editorFieldErrors = [:]
        saveError = nil
        isEditorPresented = true
    }

    func presentEditEditor() {
        guard case .loaded(let profile) = state else { return }
        editorMode = .edit(profile)
        editorDraft = VehicleProfileDraft(profile: profile)
        editorFieldErrors = [:]
        saveError = nil
        isEditorPresented = true
    }

    func dismissEditor() {
        isEditorPresented = false
        editorMode = nil
        editorFieldErrors = [:]
        saveError = nil
    }

    func requestDeleteProfile() {
        guard case .loaded = state, !isDeleting else { return }
        deleteError = nil
        isDeleteConfirmationPresented = true
    }

    func cancelDeleteProfile() {
        isDeleteConfirmationPresented = false
    }

    @discardableResult
    func confirmDeleteProfile() -> Bool {
        guard isDeleteConfirmationPresented, !isDeleting else { return false }
        guard case .loaded = state else {
            isDeleteConfirmationPresented = false
            return false
        }

        isDeleting = true
        defer { isDeleting = false }

        do {
            try useCase.delete()
            deleteError = nil
            saveError = nil
            state = .empty
            loadAttempted = true
            isDeleteConfirmationPresented = false
            return true
        } catch {
            deleteError = deleteErrorMessage(for: error)
            isDeleteConfirmationPresented = false
            return false
        }
    }

    @discardableResult
    func saveEditorDraft() -> Bool {
        guard isEditorPresented, let mode = editorMode else { return false }

        editorFieldErrors = [:]
        saveError = nil

        let sourceOverride: VehicleProfileSource?
        switch mode {
        case .create:
            guard case .empty = state else { return false }
            sourceOverride = nil
        case .edit(let originalProfile):
            guard case .loaded(let currentProfile) = state else { return false }
            guard currentProfile == originalProfile else {
                saveError = "Профиль автомобиля был изменён. Закройте редактор и откройте его снова."
                return false
            }
            sourceOverride = originalProfile.source
        }

        let profile: VehicleProfile
        do {
            profile = try editorDraft.makeProfile(
                updatedAt: now(),
                sourceOverride: sourceOverride
            )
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
        editorMode = nil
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
        deleteError = nil
        do {
            try useCase.save(profile)
            state = .loaded(profile)
        } catch {
            saveError = saveErrorMessage(for: error)
        }
    }

    private func load() {
        state = .loading
        deleteError = nil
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

    private func deleteErrorMessage(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return "Не удалось удалить профиль автомобиля."
    }
}
