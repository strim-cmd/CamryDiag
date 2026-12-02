import XCTest
@testable import CamryDiag

private enum FakeVehicleProfileStoreError: Error, Equatable, Sendable {
    case load
    case save
}

private final class FakeVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?
    private var loadError: FakeVehicleProfileStoreError?
    private var saveError: FakeVehicleProfileStoreError?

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

    func currentSavedProfile() -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return savedProfile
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
