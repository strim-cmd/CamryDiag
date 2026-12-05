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

    func delete() throws {
        lock.lock()
        defer { lock.unlock() }
        storedProfile = nil
        savedProfile = nil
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

    func testSavedProfileSurvivesNewContainerAndStoreInstance() throws {
        defer { cleanupTemporaryDirectories() }
        let directory = try makeTemporaryDirectory()
        let profile = makeFullProfile()

        do {
            let container = try makeContainer(
                vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
            )
            try container.vehicleProfileUseCase.save(profile)
        }

        let restartedContainer = try makeContainer(
            vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
        )
        restartedContainer.vehicleProfileViewModel.loadIfNeeded()

        XCTAssertEqual(restartedContainer.vehicleProfileViewModel.state, .loaded(profile))
        guard case .loaded(let restored) = restartedContainer.vehicleProfileViewModel.state else {
            return XCTFail("Expected loaded profile after restart")
        }
        XCTAssertEqual(restored.displayName, profile.displayName)
        XCTAssertEqual(restored.make, profile.make)
        XCTAssertEqual(restored.model, profile.model)
        XCTAssertEqual(restored.generation, profile.generation)
        XCTAssertEqual(restored.modelYear, profile.modelYear)
        XCTAssertEqual(restored.engineCode, profile.engineCode)
        XCTAssertEqual(restored.displacementLiters, profile.displacementLiters)
        XCTAssertEqual(restored.market, profile.market)
        XCTAssertEqual(restored.trim, profile.trim)
        XCTAssertEqual(restored.vin, profile.vin)
        XCTAssertEqual(restored.source, profile.source)
        XCTAssertEqual(restored.updatedAt, profile.updatedAt)
    }

    func testNewContainerWithMissingProfileLoadsEmpty() throws {
        defer { cleanupTemporaryDirectories() }
        let directory = try makeTemporaryDirectory()
        let container = try makeContainer(
            vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
        )

        container.vehicleProfileViewModel.loadIfNeeded()

        XCTAssertEqual(container.vehicleProfileViewModel.state, .empty)
    }

    func testNewContainerWithCorruptedJSONLoadsFailedNotLoaded() throws {
        defer { cleanupTemporaryDirectories() }
        let directory = try makeTemporaryDirectory()
        let fileURL = directory.appendingPathComponent(JSONVehicleProfileStore.fileName)
        try Data("{not-valid-json".utf8).write(to: fileURL)
        let container = try makeContainer(
            vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
        )

        container.vehicleProfileViewModel.loadIfNeeded()

        let message = try XCTUnwrap(VehicleProfileStoreError.corruptedData.errorDescription)
        XCTAssertEqual(container.vehicleProfileViewModel.state, .failed(message))
        if case .loaded = container.vehicleProfileViewModel.state {
            XCTFail("Corrupted storage must not produce a loaded state")
        }
    }

    func testNewContainerWithReadFailureLoadsFailedNotLoaded() throws {
        defer { cleanupTemporaryDirectories() }
        let directory = try makeTemporaryDirectory()
        let fileURL = directory.appendingPathComponent(JSONVehicleProfileStore.fileName)
        try FileManager.default.createDirectory(
            at: fileURL,
            withIntermediateDirectories: true
        )
        let container = try makeContainer(
            vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
        )

        container.vehicleProfileViewModel.loadIfNeeded()

        let message = try XCTUnwrap(VehicleProfileStoreError.readFailed.errorDescription)
        XCTAssertEqual(container.vehicleProfileViewModel.state, .failed(message))
        if case .loaded = container.vehicleProfileViewModel.state {
            XCTFail("Read failure must not produce a loaded state")
        }
    }

    func testDeletionSurvivesRestartAsEmpty() throws {
        defer { cleanupTemporaryDirectories() }
        let directory = try makeTemporaryDirectory()
        let profile = makeFullProfile()

        let container = try makeContainer(
            vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
        )
        try container.vehicleProfileUseCase.save(profile)
        container.vehicleProfileViewModel.loadIfNeeded()
        XCTAssertEqual(container.vehicleProfileViewModel.state, .loaded(profile))

        container.vehicleProfileViewModel.requestDeleteProfile()
        XCTAssertTrue(container.vehicleProfileViewModel.confirmDeleteProfile())
        XCTAssertEqual(container.vehicleProfileViewModel.state, .empty)
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: directory.appendingPathComponent(JSONVehicleProfileStore.fileName).path
            )
        )

        let restartedContainer = try makeContainer(
            vehicleProfileStore: JSONVehicleProfileStore(directory: directory)
        )
        restartedContainer.vehicleProfileViewModel.loadIfNeeded()

        XCTAssertEqual(restartedContainer.vehicleProfileViewModel.state, .empty)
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

    private func makeFullProfile() -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50 2.0",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.0,
            market: "Europe",
            trim: "Comfort",
            vin: "JTNBE46K073012345",
            source: .adapterRead,
            updatedAt: Date(timeIntervalSince1970: 1_700_000_123)
        )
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
