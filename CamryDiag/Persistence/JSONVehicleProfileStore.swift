import Foundation

protocol VehicleProfileFileWriting: Sendable {
    func write(_ data: Data, to url: URL) throws
}

struct AtomicVehicleProfileFileWriter: VehicleProfileFileWriting {
    func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }
}

protocol VehicleProfileFileDeleting: Sendable {
    func delete(at url: URL) throws
}

struct FileSystemVehicleProfileFileDeleter: VehicleProfileFileDeleting {
    func delete(at url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}

enum VehicleProfileStoreError: Error, LocalizedError, Equatable, Sendable {
    case directoryUnavailable
    case readFailed
    case writeFailed
    case deleteFailed
    case corruptedData
    case unsupportedSchemaVersion(Int)
    case encodingFailed
    case invalidProfile

    var errorDescription: String? {
        switch self {
        case .directoryUnavailable:
            return "Недоступен каталог хранения профиля автомобиля."
        case .readFailed:
            return "Не удалось прочитать профиль автомобиля."
        case .writeFailed:
            return "Не удалось сохранить профиль автомобиля."
        case .deleteFailed:
            return "Не удалось удалить профиль автомобиля."
        case .corruptedData:
            return "Файл профиля автомобиля повреждён или имеет неверный формат."
        case .unsupportedSchemaVersion(let version):
            return "Неподдерживаемая версия схемы профиля автомобиля: \(version)."
        case .encodingFailed:
            return "Не удалось закодировать профиль автомобиля."
        case .invalidProfile:
            return "Профиль автомобиля не прошёл проверку."
        }
    }
}

final class JSONVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    static let fileName = "vehicle-profile.json"
    static let currentSchemaVersion = 1

    private struct SchemaEnvelope: Decodable {
        let schemaVersion: Int
    }

    private struct StoredVehicleProfile: Codable {
        let schemaVersion: Int
        let profile: VehicleProfile
    }

    private let directory: URL
    private let fileManager: FileManager
    private let writer: VehicleProfileFileWriting
    private let deleter: VehicleProfileFileDeleting
    private let lock = NSLock()

    init(
        directory: URL? = nil,
        fileManager: FileManager = .default,
        writer: VehicleProfileFileWriting = AtomicVehicleProfileFileWriter(),
        deleter: VehicleProfileFileDeleting = FileSystemVehicleProfileFileDeleter()
    ) {
        self.directory = directory ?? Self.defaultDirectory(fileManager: fileManager)
        self.fileManager = fileManager
        self.writer = writer
        self.deleter = deleter
    }

    func load() throws -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }

        let url = fileURL
        guard fileManager.fileExists(atPath: url.path) else {
            return nil
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw VehicleProfileStoreError.readFailed
        }

        let decoder = JSONDecoder()
        let envelope: SchemaEnvelope
        do {
            envelope = try decoder.decode(SchemaEnvelope.self, from: data)
        } catch {
            throw VehicleProfileStoreError.corruptedData
        }

        guard envelope.schemaVersion == Self.currentSchemaVersion else {
            throw VehicleProfileStoreError.unsupportedSchemaVersion(envelope.schemaVersion)
        }

        let stored: StoredVehicleProfile
        do {
            stored = try decoder.decode(StoredVehicleProfile.self, from: data)
        } catch {
            throw VehicleProfileStoreError.corruptedData
        }

        guard stored.schemaVersion == Self.currentSchemaVersion else {
            throw VehicleProfileStoreError.unsupportedSchemaVersion(stored.schemaVersion)
        }

        do {
            try stored.profile.validate()
        } catch {
            throw VehicleProfileStoreError.corruptedData
        }

        return stored.profile
    }

    func save(_ profile: VehicleProfile) throws {
        do {
            try profile.validate()
        } catch {
            throw VehicleProfileStoreError.invalidProfile
        }

        lock.lock()
        defer { lock.unlock() }

        let stored = StoredVehicleProfile(
            schemaVersion: Self.currentSchemaVersion,
            profile: profile
        )
        let data: Data
        do {
            data = try Self.makeEncoder().encode(stored)
        } catch {
            throw VehicleProfileStoreError.encodingFailed
        }

        try ensureDirectory()
        do {
            try writer.write(data, to: fileURL)
        } catch {
            throw VehicleProfileStoreError.writeFailed
        }
    }

    func delete() throws {
        lock.lock()
        defer { lock.unlock() }

        let url = fileURL
        guard fileManager.fileExists(atPath: url.path) else {
            return
        }

        do {
            try deleter.delete(at: url)
        } catch {
            throw VehicleProfileStoreError.deleteFailed
        }
    }

    private func ensureDirectory() throws {
        if !fileManager.fileExists(atPath: directory.path) {
            do {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true
                )
            } catch {
                throw VehicleProfileStoreError.directoryUnavailable
            }
        }

        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw VehicleProfileStoreError.directoryUnavailable
        }
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static func defaultDirectory(fileManager: FileManager) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("CamryDiag/VehicleProfile", isDirectory: true)
    }

    private var fileURL: URL {
        directory.appendingPathComponent(Self.fileName, isDirectory: false)
    }
}
