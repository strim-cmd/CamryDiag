import XCTest
@testable import CamryDiag

private enum FakeVehicleProfileStoreError: Error, Equatable, Sendable {
    case load
    case save
    case delete
}

private final class FakeVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?
    private var loadError: FakeVehicleProfileStoreError?
    private var saveError: FakeVehicleProfileStoreError?
    private var deleteError: FakeVehicleProfileStoreError?
    private var deleteCalls = 0

    func setStoredProfile(_ profile: VehicleProfile?) {
        lock.lock()
        storedProfile = profile
        lock.unlock()
    }

    func setLoadError(_ error: FakeVehicleProfileStoreError?) {
        lock.lock()
        loadError = error
        lock.unlock()
    }

    func setSaveError(_ error: FakeVehicleProfileStoreError?) {
        lock.lock()
        saveError = error
        lock.unlock()
    }

    func setDeleteError(_ error: FakeVehicleProfileStoreError?) {
        lock.lock()
        deleteError = error
        lock.unlock()
    }

    func currentSavedProfile() -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return savedProfile
    }

    func deleteCallCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return deleteCalls
    }

    func load() throws -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        if let loadError {
            throw loadError
        }
        return storedProfile
    }

    func save(_ profile: VehicleProfile) throws {
        lock.lock()
        defer { lock.unlock() }
        if let saveError {
            throw saveError
        }
        savedProfile = profile
    }

    func delete() throws {
        lock.lock()
        deleteCalls += 1
        let error = deleteError
        lock.unlock()
        if let error {
            throw error
        }
        lock.lock()
        storedProfile = nil
        savedProfile = nil
        lock.unlock()
    }
}

final class VehicleProfileUseCaseTests: XCTestCase {
    func testLoadReturnsNilWhenStoreIsEmpty() throws {
        let useCase = VehicleProfileUseCase(store: FakeVehicleProfileStore())

        let loaded = try useCase.load()

        XCTAssertNil(loaded)
    }

    func testLoadReturnsStoredProfile() throws {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let useCase = VehicleProfileUseCase(store: store)

        let loaded = try XCTUnwrap(useCase.load())

        XCTAssertEqual(loaded, profile)
    }

    func testSaveForwardsProfileToStore() throws {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        let useCase = VehicleProfileUseCase(store: store)

        try useCase.save(profile)

        XCTAssertEqual(store.currentSavedProfile(), profile)
    }

    func testLoadPropagatesStoreError() {
        let store = FakeVehicleProfileStore()
        store.setLoadError(.load)
        let useCase = VehicleProfileUseCase(store: store)

        XCTAssertThrowsError(try useCase.load()) { error in
            XCTAssertEqual(error as? FakeVehicleProfileStoreError, .load)
        }
    }

    func testSavePropagatesStoreError() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setSaveError(.save)
        let useCase = VehicleProfileUseCase(store: store)

        XCTAssertThrowsError(try useCase.save(profile)) { error in
            XCTAssertEqual(error as? FakeVehicleProfileStoreError, .save)
        }
        XCTAssertNil(store.currentSavedProfile())
    }

    func testDeleteForwardsToStore() throws {
        let store = FakeVehicleProfileStore()
        let useCase = VehicleProfileUseCase(store: store)

        try useCase.delete()

        XCTAssertEqual(store.deleteCallCount(), 1)
    }

    func testDeletePropagatesStoreError() {
        let store = FakeVehicleProfileStore()
        store.setDeleteError(.delete)
        let useCase = VehicleProfileUseCase(store: store)

        XCTAssertThrowsError(try useCase.delete()) { error in
            XCTAssertEqual(error as? FakeVehicleProfileStoreError, .delete)
        }
        XCTAssertEqual(store.deleteCallCount(), 1)
    }

    private func makeProfile() -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.0,
            market: nil,
            trim: nil,
            vin: nil,
            source: .userConfirmed,
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}
