import XCTest
@testable import CamryDiag

private struct VehicleProfileTestEnvelope: Encodable {
    let schemaVersion: Int
    let profile: VehicleProfile
}

private struct FailingVehicleProfileWriter: VehicleProfileFileWriting {
    func write(_ data: Data, to url: URL) throws {
        throw VehicleProfileStoreError.writeFailed
    }
}

private struct FailingVehicleProfileDeleter: VehicleProfileFileDeleting {
    func delete(at url: URL) throws {
        throw VehicleProfileStoreError.deleteFailed
    }
}

final class VehicleProfileStoreTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    private var directories: [URL] = []

    override func tearDown() {
        for directory in directories {
            try? FileManager.default.removeItem(at: directory)
        }
        directories.removeAll()
        super.tearDown()
    }

    func testRoundTripPreservesProfileAndOptionalFields() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        let profile = makeProfile(
            market: "Россия",
            trim: "Comfort",
            vin: "1HGCM82633A004352"
        )

        try store.save(profile)
        let storedProfile = try store.load()
        let loaded = try XCTUnwrap(storedProfile)

        XCTAssertEqual(loaded, profile)
        XCTAssertEqual(loaded.market, "Россия")
        XCTAssertEqual(loaded.trim, "Comfort")
        XCTAssertEqual(loaded.vin, "1HGCM82633A004352")

        let data = try Data(contentsOf: fileURL(in: directory))
        let json = try JSONSerialization.jsonObject(with: data)
        let object = try XCTUnwrap(json as? [String: Any])
        let schemaVersion = try XCTUnwrap(object["schemaVersion"] as? Int)
        XCTAssertEqual(schemaVersion, JSONVehicleProfileStore.currentSchemaVersion)
    }

    func testOptionalFieldsRemainNilAfterRoundTrip() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        let profile = makeProfile()

        try store.save(profile)
        let storedProfile = try store.load()
        let loaded = try XCTUnwrap(storedProfile)

        XCTAssertNil(loaded.market)
        XCTAssertNil(loaded.trim)
        XCTAssertNil(loaded.vin)
    }

    func testLoadMissingFileReturnsNil() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)

        let loaded = try store.load()

        XCTAssertNil(loaded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
    }

    func testCorruptedJSONThrowsCorruptedData() throws {
        let directory = try makeDirectory()
        try Data("{not-valid-json".utf8).write(to: fileURL(in: directory))
        let store = JSONVehicleProfileStore(directory: directory)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .corruptedData)
        }
    }

    func testUnsupportedSchemaVersionIsRejected() throws {
        let directory = try makeDirectory()
        let envelope = VehicleProfileTestEnvelope(
            schemaVersion: 999,
            profile: makeProfile()
        )
        try JSONEncoder().encode(envelope).write(to: fileURL(in: directory))
        let store = JSONVehicleProfileStore(directory: directory)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? VehicleProfileStoreError,
                .unsupportedSchemaVersion(999)
            )
        }
    }

    func testWriteFailureIsReported() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(
            directory: directory,
            writer: FailingVehicleProfileWriter()
        )

        XCTAssertThrowsError(try store.save(makeProfile())) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .writeFailed)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
    }

    func testStoreUsesInjectedDirectory() throws {
        let directory = try makeDirectory()
        let unrelatedDirectory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        let profile = makeProfile()

        try store.save(profile)

        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: fileURL(in: unrelatedDirectory).path
            )
        )
        let reloadedProfile = try JSONVehicleProfileStore(directory: directory).load()
        let reloaded = try XCTUnwrap(reloadedProfile)
        XCTAssertEqual(reloaded, profile)
    }

    func testFailedSavePreservesExistingFileAndProfile() throws {
        let directory = try makeDirectory()
        let original = makeProfile()
        let store = JSONVehicleProfileStore(directory: directory)
        try store.save(original)
        let originalData = try Data(contentsOf: fileURL(in: directory))

        let failingStore = JSONVehicleProfileStore(
            directory: directory,
            writer: FailingVehicleProfileWriter()
        )
        let replacement = makeProfile(displayName: "Replacement")

        XCTAssertThrowsError(try failingStore.save(replacement)) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .writeFailed)
        }

        XCTAssertEqual(try Data(contentsOf: fileURL(in: directory)), originalData)
        let reloadedProfile = try JSONVehicleProfileStore(directory: directory).load()
        let reloaded = try XCTUnwrap(reloadedProfile)
        XCTAssertEqual(reloaded, original)
    }

    func testReadFailureIsReported() throws {
        let directory = try makeDirectory()
        try FileManager.default.createDirectory(
            at: fileURL(in: directory),
            withIntermediateDirectories: true
        )
        let store = JSONVehicleProfileStore(directory: directory)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .readFailed)
        }
    }

    func testDeleteRemovesStoredProfileFile() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        try store.save(makeProfile())
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL(in: directory).path))

        try store.delete()

        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
        XCTAssertNil(try store.load())
    }

    func testDeleteWhenFileIsMissingSucceedsRepeatedly() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)

        try store.delete()
        try store.delete()

        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
        XCTAssertNil(try store.load())
    }

    func testDeleteFailurePreservesExistingFileAndProfile() throws {
        let directory = try makeDirectory()
        let original = makeProfile()
        let store = JSONVehicleProfileStore(directory: directory)
        try store.save(original)
        let originalData = try Data(contentsOf: fileURL(in: directory))

        let failingStore = JSONVehicleProfileStore(
            directory: directory,
            deleter: FailingVehicleProfileDeleter()
        )

        XCTAssertThrowsError(try failingStore.delete()) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .deleteFailed)
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
        XCTAssertEqual(try Data(contentsOf: fileURL(in: directory)), originalData)
        XCTAssertEqual(try store.load(), original)
    }

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "CamryDiagVehicleProfileTests-\(UUID().uuidString)",
                isDirectory: true
            )
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
        directories.append(url)
        return url
    }

    private func fileURL(in directory: URL) -> URL {
        directory.appendingPathComponent(JSONVehicleProfileStore.fileName)
    }

    private func makeProfile(
        displayName: String = "Toyota Camry XV50",
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: displayName,
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.0,
            market: market,
            trim: trim,
            vin: vin,
            source: .userConfirmed,
            updatedAt: fixedDate
        )
    }
}
