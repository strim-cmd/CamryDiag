import XCTest
@testable import CamryDiag

private final class FakeVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?

    func setStoredProfile(_ profile: VehicleProfile?) {
        lock.lock()
        storedProfile = profile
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
        return storedProfile
    }

    func save(_ profile: VehicleProfile) throws {
        lock.lock()
        defer { lock.unlock() }
        savedProfile = profile
    }
}

@MainActor
final class AppContainerTests: XCTestCase {
    private var temporaryDirectories: [URL] = []

    func testContainerBindsInjectedProfileStore() throws {
        defer { cleanupTemporaryDirectories() }
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let container = try makeContainer(vehicleProfileStore: store)

        let loaded = try XCTUnwrap(container.vehicleProfileUseCase.load())

        XCTAssertEqual(loaded, profile)
    }

    func testContainerExposesProfileUseCaseForSave() throws {
        defer { cleanupTemporaryDirectories() }
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        let container = try makeContainer(vehicleProfileStore: store)

        try container.vehicleProfileUseCase.save(profile)

        XCTAssertEqual(store.currentSavedProfile(), profile)
    }

    func testContainerBindsProfileViewModelToInjectedStore() throws {
        defer { cleanupTemporaryDirectories() }
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let container = try makeContainer(vehicleProfileStore: store)

        container.vehicleProfileViewModel.loadIfNeeded()

        XCTAssertEqual(container.vehicleProfileViewModel.state, .loaded(profile))
    }

    private func cleanupTemporaryDirectories() {
        for directory in temporaryDirectories {
            try? FileManager.default.removeItem(at: directory)
        }
        temporaryDirectories.removeAll()
    }

    private func makeContainer(vehicleProfileStore: VehicleProfileStoring) throws -> AppContainer {
        let directory = try makeTemporaryDirectory()
        let logStore = DiagnosticFileLogStore(directory: directory)
        return AppContainer(
            logStore: logStore,
            vehicleProfileStore: vehicleProfileStore
        )
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "CamryDiagAppContainerTests-\(UUID().uuidString)",
                isDirectory: true
            )
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
        temporaryDirectories.append(url)
        return url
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
