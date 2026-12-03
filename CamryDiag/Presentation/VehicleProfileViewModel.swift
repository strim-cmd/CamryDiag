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

    private let useCase: VehicleProfileUseCaseProtocol
    private var loadAttempted = false

    init(useCase: VehicleProfileUseCaseProtocol) {
        self.useCase = useCase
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
