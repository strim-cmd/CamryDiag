import Foundation

protocol VehicleProfileUseCaseProtocol: Sendable {
    func load() throws -> VehicleProfile?
    func save(_ profile: VehicleProfile) throws
    func delete() throws
}

struct VehicleProfileUseCase: VehicleProfileUseCaseProtocol {
    private let store: VehicleProfileStoring

    init(store: VehicleProfileStoring) {
        self.store = store
    }

    func load() throws -> VehicleProfile? {
        try store.load()
    }

    func save(_ profile: VehicleProfile) throws {
        try store.save(profile)
    }

    func delete() throws {
        try store.delete()
    }
}
