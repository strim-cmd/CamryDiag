import XCTest
@testable import CamryDiag

private let testSynchronizationTimeout: TimeInterval = 15

private final class StagedBlockingDiagnosticLogWriter: DiagnosticLogWriting, @unchecked Sendable {
    private let release = DispatchSemaphore(value: 0)
    private let entered = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var hasBlocked = false

    func writeLine(_ line: String, to url: URL) throws {
        try line.write(to: url, atomically: true, encoding: .utf8)
        lock.lock()
        let shouldBlock = !hasBlocked
        if shouldBlock { hasBlocked = true }
        lock.unlock()
        guard shouldBlock else { return }
        entered.signal()
        release.wait()
    }

    func waitForWrite() {
        XCTAssertEqual(entered.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }

    func resumeWrites() {
        release.signal()
    }
}

private final class ConcurrentAccessDiagnosticLogWriter: DiagnosticLogWriting, @unchecked Sendable {
    private let release = DispatchSemaphore(value: 0)
    private let entered = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var activeWrites = 0
    private var hasBlocked = false
    private var observedOverlap = false

    func writeLine(_ line: String, to url: URL) throws {
        try line.write(to: url, atomically: true, encoding: .utf8)
        lock.lock()
        activeWrites += 1
        if activeWrites > 1 { observedOverlap = true }
        let shouldBlock = !hasBlocked
        if shouldBlock { hasBlocked = true }
        lock.unlock()
        defer {
            lock.lock()
            activeWrites -= 1
            lock.unlock()
        }
        guard shouldBlock else { return }
        entered.signal()
        release.wait()
    }

    func waitForFirstWrite() {
        XCTAssertEqual(entered.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }

    func assertNoSecondWriteBeforeRelease() {
        XCTAssertEqual(entered.wait(timeout: .now() + 0.1), .timedOut)
    }

    func releaseFirstWrite() {
        release.signal()
    }

    var overlapDetected: Bool {
        lock.lock()
        defer { lock.unlock() }
        return observedOverlap
    }
}

private final class FailingDiagnosticLogWriter: DiagnosticLogWriting, @unchecked Sendable {
    func writeLine(_ line: String, to url: URL) throws {
        throw DiagnosticLogStorageError.writeFailed
    }
}

private final class ClearBoundaryInjector: DiagnosticFileOperationFailing, @unchecked Sendable {
    private let clearPaused = DispatchSemaphore(value: 0)
    private let releaseClear = DispatchSemaphore(value: 0)
    private let recordStarted = DispatchSemaphore(value: 0)

    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }

    func willAcquireRecordLock() {
        recordStarted.signal()
    }

    func willEnqueueClear() {
        clearPaused.signal()
        _ = releaseClear.wait(timeout: .now() + testSynchronizationTimeout)
    }

    func waitForClearPause() {
        XCTAssertEqual(clearPaused.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }

    func waitForRecordStart() {
        XCTAssertEqual(recordStarted.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }

    func releaseClearEnqueue() {
        releaseClear.signal()
    }
}

private struct RewriteFailureInjector: DiagnosticFileOperationFailing {
    let fileName: String

    func shouldFailRewrite(at url: URL) -> Bool {
        url.lastPathComponent == fileName
    }

    func shouldFailDeletion(at url: URL) -> Bool { false }

    func shouldFailPublish(at url: URL) -> Bool { false }
}

private struct DeletionFailureInjector: DiagnosticFileOperationFailing {
    let fileName: String

    func shouldFailRewrite(at url: URL) -> Bool { false }

    func shouldFailDeletion(at url: URL) -> Bool {
        url.lastPathComponent == fileName
    }

    func shouldFailPublish(at url: URL) -> Bool { false }
}

private struct MetadataReadFailureInjector: DiagnosticFileOperationFailing {
    let fileName: String

    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
    func shouldFailMetadataRead(at url: URL) -> Bool { url.lastPathComponent == fileName }
}

private struct RetentionDeletionFailureInjector: DiagnosticFileOperationFailing {
    let fileName: String

    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
    func shouldFailRetentionDeletion(at url: URL) -> Bool { url.lastPathComponent == fileName }
}

private struct RotationMetadataFailureInjector: DiagnosticFileOperationFailing {
    let fileName: String

    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
    func shouldFailRotationMetadata(at url: URL) -> Bool { url.lastPathComponent == fileName }
}

private struct DirectoryMoveFailureInjector: DiagnosticFileOperationFailing {
    let directoryName: String

    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
    func shouldFailDirectoryMove(at url: URL) -> Bool { url.lastPathComponent == directoryName }
}

private struct DirectoryCreationFailureInjector: DiagnosticFileOperationFailing {
    let directoryName: String

    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
    func shouldFailDirectoryCreation(at url: URL) -> Bool { url.lastPathComponent == directoryName }
}

private struct TombstoneCleanupFailureInjector: DiagnosticFileOperationFailing {
    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
    func shouldFailTombstoneCleanup(at url: URL) -> Bool { true }
}

private final class PublishFailureInjector: DiagnosticFileOperationFailing, @unchecked Sendable {
    private let fileName: String
    private let attempted = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var failAgain = true

    init(fileName: String) {
        self.fileName = fileName
    }

    func shouldFailRewrite(at url: URL) -> Bool { false }

    func shouldFailDeletion(at url: URL) -> Bool { false }

    func shouldFailPublish(at url: URL) -> Bool {
        guard url.lastPathComponent == fileName else { return false }
        attempted.signal()
        lock.lock()
        defer { lock.unlock() }
        return failAgain
    }

    func waitForAttempt() {
        XCTAssertEqual(attempted.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }

    func allowLaterPublishes() {
        lock.lock()
        failAgain = false
        lock.unlock()
    }
}

private final class BlockingPublishInjector: DiagnosticFileOperationFailing, @unchecked Sendable {
    private let entered = DispatchSemaphore(value: 0)
    private let release = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var hasBlocked = false
    private var shouldFail = false

    func shouldFailRewrite(at url: URL) -> Bool { false }

    func shouldFailDeletion(at url: URL) -> Bool { false }

    func shouldFailPublish(at url: URL) -> Bool {
        lock.lock()
        let shouldBlock = !hasBlocked
        if shouldBlock { hasBlocked = true }
        lock.unlock()
        guard shouldBlock else { return false }
        entered.signal()
        _ = release.wait(timeout: .now() + testSynchronizationTimeout)
        lock.lock()
        defer { lock.unlock() }
        return shouldFail
    }

    func waitForPublish() {
        XCTAssertEqual(entered.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }

    func releasePublish(fail: Bool) {
        lock.lock()
        shouldFail = fail
        lock.unlock()
        release.signal()
    }
}

private final class InterruptedStagingWriter: DiagnosticLogWriting, @unchecked Sendable {
    private let interrupted = DispatchSemaphore(value: 0)

    func writeLine(_ line: String, to url: URL) throws {
        try "{\"partial\":".write(to: url, atomically: true, encoding: .utf8)
        interrupted.signal()
        throw DiagnosticLogStorageError.writeFailed
    }

    func waitForInterruption() {
        XCTAssertEqual(interrupted.wait(timeout: .now() + testSynchronizationTimeout), .success)
    }
}

final class DiagnosticLogStoreTests: XCTestCase {
    private var directories: [URL] = []

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamryDiagLogTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        directories.append(url)
        return url
    }

    override func tearDown() {
        for url in directories {
            try? FileManager.default.removeItem(at: url)
        }
        directories.removeAll()
        super.tearDown()
    }

    private func makeNestedStoreDirectory() throws -> (root: URL, logs: URL) {
        let root = try makeDirectory()
        let logs = root.appendingPathComponent("logs", isDirectory: true)
        try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        return (root, logs)
    }

    private func tombstoneURLs(in parent: URL) -> [URL] {
        let entries = try? FileManager.default.contentsOfDirectory(
            at: parent,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        return (entries ?? []).filter { $0.lastPathComponent.hasPrefix("diagnostic-events-tombstone-") }
    }

    private func makeEvent(name: String, timestamp: Date = Date()) -> DiagnosticLogEvent {
        DiagnosticLogEvent(
            timestamp: timestamp,
            category: .obd,
            severity: .info,
            name: name,
            message: "Событие \(name)",
            rawResponse: "41 0C 1A F8"
        )
    }

    private func waitForEvents(_ expected: Int, store: DiagnosticFileLogStore) async throws -> [DiagnosticLogEvent] {
        for _ in 0..<300 {
            let events = try await store.readEvents()
            if events.count >= expected { return events }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        return try await store.readEvents()
    }

    private func waitUntil(_ condition: () -> Bool, iterations: Int = 300) async throws {
        for _ in 0..<iterations {
            if condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Timed out waiting for condition")
    }

    private func waitForFile(_ url: URL) async {
        for _ in 0..<300 {
            if FileManager.default.fileExists(atPath: url.path) { return }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Timed out waiting for \(url.lastPathComponent)")
    }

    func testPersistsSingleEvent() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory)
        let event = DiagnosticLogEvent(
            category: .obd,
            severity: .info,
            name: "one",
            message: "password: message-secret endpoint 127.0.0.1:35000",
            metadata: ["token": "metadata-secret"],
            rawRequest: "010C api_key: request-secret",
            rawResponse: "410C1AF8 token=response-secret"
        )
        store.record(event)
        let events = try await waitForEvents(1, store: store)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.name, "one")

        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        let serialized = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(serialized.contains("message-secret"))
        XCTAssertFalse(serialized.contains("metadata-secret"))
        XCTAssertFalse(serialized.contains("request-secret"))
        XCTAssertFalse(serialized.contains("response-secret"))
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))
        XCTAssertTrue(serialized.contains("410C1AF8"))
    }

    func testPreservesAppendOrder() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory)
        for index in 0..<12 {
            store.record(makeEvent(name: "event-\(index)"))
        }
        let events = try await waitForEvents(12, store: store)
        XCTAssertEqual(events.map(\.name), (0..<12).map { "event-\($0)" })
    }

    func testEventsSurviveNewStoreInstance() async throws {
        let directory = try makeDirectory()
        let first = DiagnosticFileLogStore(directory: directory)
        first.record(makeEvent(name: "persisted"))
        let persistedEvents = try await waitForEvents(1, store: first)
        XCTAssertEqual(persistedEvents.count, 1)

        let second = DiagnosticFileLogStore(directory: directory)
        let events = try await second.readEvents()
        XCTAssertEqual(events.map(\.name), ["persisted"])
    }

    func testRotatesFileWhenSizeLimitExceeded() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(
            directory: directory,
            maxFileSizeBytes: 200,
            maxArchivedFiles: 2
        )
        for index in 0..<24 {
            store.record(makeEvent(name: "rotation-\(index)"))
        }
        _ = try await waitForEvents(1, store: store)
        let archive = directory.appendingPathComponent("diagnostic-events-1.jsonl")
        await waitForFile(archive)
        try? await Task.sleep(nanoseconds: 100_000_000)
        let events = try await store.readEvents()
        let indices = events.compactMap { Int($0.name.replacingOccurrences(of: "rotation-", with: "")) }
        XCTAssertFalse(indices.isEmpty)
        XCTAssertEqual(indices, indices.sorted())
    }

    func testClearRemovesAllEvents() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory)
        store.record(makeEvent(name: "clear-me"))
        let countedEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(countedEvents.count, 1)

        try await store.clear()
        let events = try await store.readEvents()
        XCTAssertTrue(events.isEmpty)
    }

    func testMalformedLineIsSkippedAndRepaired() async throws {
        let directory = try makeDirectory()
        let valid = makeEvent(name: "valid")
        let line = try DiagnosticLogCoding.encodeLine(valid)
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        try (line + "\nMALFORMED LINE\n").write(to: file, atomically: true, encoding: .utf8)

        let store = DiagnosticFileLogStore(directory: directory)
        let events = try await store.readEvents()
        XCTAssertEqual(events.map(\.name), ["valid"])
        let repaired = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(repaired.contains("MALFORMED"))
    }

    func testConcurrentWritesAreAllRecorded() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory)
        let events = (0..<60).map { makeEvent(name: "concurrent-\($0)") }
        await withTaskGroup(of: Void.self) { group in
            for event in events {
                group.addTask {
                    store.record(event)
                }
            }
        }
        let recorded = try await waitForEvents(60, store: store)
        XCTAssertEqual(recorded.count, 60)
        XCTAssertEqual(Set(recorded.map(\.name)).count, 60)
    }

    func testInvalidDirectoryDoesNotCrash() async throws {
        let root = try makeDirectory()
        let blocked = root.appendingPathComponent("blocked", isDirectory: false)
        FileManager.default.createFile(atPath: blocked.path, contents: Data("x".utf8))
        let store = DiagnosticFileLogStore(directory: blocked)
        store.record(makeEvent(name: "ignored"))
        try await waitUntil { store.currentStorageErrorCount() > 0 }
        XCTAssertGreaterThan(store.currentStorageErrorCount(), 0)
    }

    func testRetentionFiltersExpiredEvents() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory, retentionDays: 1)
        store.record(makeEvent(name: "old", timestamp: Date().addingTimeInterval(-10 * 24 * 60 * 60)))
        store.record(makeEvent(name: "fresh"))
        let events = try await waitForEvents(1, store: store)
        XCTAssertEqual(events.map(\.name), ["fresh"])
    }

    func testRecoveryReportCountsMalformedAndOversizedLines() async throws {
        let directory = try makeDirectory()
        let validBefore = try DiagnosticLogCoding.encodeLine(makeEvent(name: "valid-before"))
        let validAfter = try DiagnosticLogCoding.encodeLine(makeEvent(name: "valid-after"))
        let oversized = String(repeating: "x", count: 70_000)
        var data = Data(
            (validBefore + "\nMALFORMED\n" + oversized + "\n{\"partial\":\n" + validAfter + "\n").utf8
        )
        data.append(contentsOf: [0xE2, 0x82])
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        try data.write(to: file)

        let store = DiagnosticFileLogStore(directory: directory)
        let events = try await store.readEvents()

        XCTAssertEqual(events.map(\.name), ["valid-before", "valid-after"])
        let report = store.lastRecoveryReport()
        XCTAssertEqual(report.repairedFileCount, 1)
        XCTAssertEqual(report.droppedFragmentCount, 3)
        XCTAssertEqual(report.droppedOversizedLineCount, 1)
        XCTAssertTrue(report.truncatedUTF8TailRepaired)
        XCTAssertTrue(report.partialJSONRepaired)
        XCTAssertFalse(report.recoveryFailed)

        let repaired = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(repaired.contains("MALFORMED"))
        XCTAssertFalse(repaired.contains("partial"))
        XCTAssertFalse(repaired.contains(oversized))
        XCTAssertTrue(repaired.contains("valid-before"))
        XCTAssertTrue(repaired.contains("valid-after"))
        let repairedLines = repaired.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.isEmpty }
        XCTAssertEqual(repairedLines.count, 2)

        store.record(makeEvent(name: "after-recovery"))
        let allEvents = try await waitForEvents(3, store: store)
        XCTAssertEqual(allEvents.map(\.name), ["valid-before", "valid-after", "after-recovery"])

        let finalText = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(finalText.contains("MALFORMED"))
        XCTAssertFalse(finalText.contains("partial"))
        XCTAssertFalse(finalText.contains(String(repeating: "x", count: 128)))
        let finalLines = finalText.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.isEmpty }
        XCTAssertEqual(finalLines.count, 3)

        let firstStableRead = try await store.readEvents()
        let firstStableReport = store.lastRecoveryReport()
        let secondStableRead = try await store.readEvents()
        XCTAssertEqual(secondStableRead.map(\.name), firstStableRead.map(\.name))
        XCTAssertEqual(store.lastRecoveryReport(), firstStableReport)
        XCTAssertEqual(firstStableReport, DiagnosticLogRecoveryReport())
    }

    func testSlowWriterBoundsPendingQueue() async throws {
        let directory = try makeDirectory()
        let writer = StagedBlockingDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(
            directory: directory,
            writer: writer,
            maxPendingEvents: 2
        )

        store.record(DiagnosticLogEvent(
            category: .application,
            severity: .debug,
            name: "blocked-debug",
            message: "Блокирующая запись"
        ))
        writer.waitForWrite()

        let events = [
            DiagnosticLogEvent(category: .application, severity: .debug, name: "debug-a", message: "a"),
            DiagnosticLogEvent(category: .application, severity: .info, name: "info-b", message: "b"),
            DiagnosticLogEvent(category: .connection, severity: .warning, name: "warning-c", message: "c"),
            DiagnosticLogEvent(category: .elm327, severity: .error, name: "error-d", message: "d"),
            DiagnosticLogEvent(category: .application, severity: .debug, name: "debug-e", message: "e"),
            DiagnosticLogEvent(category: .application, severity: .info, name: "info-f", message: "f"),
            DiagnosticLogEvent(category: .connection, severity: .warning, name: "warning-g", message: "g"),
            DiagnosticLogEvent(category: .elm327, severity: .error, name: "error-h", message: "h")
        ]
        for event in events {
            store.record(event)
        }

        XCTAssertLessThanOrEqual(store.currentPendingEventCount(), 2)
        XCTAssertGreaterThanOrEqual(store.currentDroppedEventCount(), 6)
        XCTAssertEqual(store.currentStorageErrorCount(), 0)

        writer.resumeWrites()
        let drained = try await waitForEvents(3, store: store)
        XCTAssertEqual(drained.map(\.name), ["blocked-debug", "error-d", "error-h"])
        XCTAssertLessThanOrEqual(store.currentPendingEventCount(), 2)

        let failingDirectory = try makeDirectory()
        let failingStore = DiagnosticFileLogStore(
            directory: failingDirectory,
            writer: FailingDiagnosticLogWriter()
        )
        for index in 0..<12 {
            failingStore.record(makeEvent(name: "failing-\(index)"))
        }
        try await waitUntil { failingStore.currentStorageErrorCount() >= 12 }
        XCTAssertEqual(failingStore.currentStorageErrorCount(), 12)
        XCTAssertEqual(failingStore.currentPendingEventCount(), 0)
        let failingEvents = try await failingStore.readEvents()
        XCTAssertTrue(failingEvents.isEmpty)
    }

    func testReadEventsDoesNotCancelStalledWriter() async throws {
        let directory = try makeDirectory()
        let persisted = try DiagnosticLogCoding.encodeLine(makeEvent(name: "persisted"))
        try (persisted + "\n").write(
            to: directory.appendingPathComponent("diagnostic-events.jsonl"),
            atomically: true,
            encoding: .utf8
        )
        let writer = StagedBlockingDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(directory: directory, writer: writer)
        store.record(makeEvent(name: "blocked-before-read"))
        writer.waitForWrite()

        let events = try await store.readEvents()
        XCTAssertEqual(events.map(\.name), ["persisted"])
        XCTAssertEqual(store.currentPendingEventCount(), 0)
        XCTAssertEqual(store.currentStorageErrorCount(), 0)

        writer.resumeWrites()
        let recovered = try await waitForEvents(2, store: store)
        XCTAssertEqual(recovered.map(\.name), ["persisted", "blocked-before-read"])
    }

    func testClearDuringStalledWriterUsesDeterministicGeneration() async throws {
        let directory = try makeDirectory()
        let persisted = try DiagnosticLogCoding.encodeLine(makeEvent(name: "persisted"))
        try (persisted + "\n").write(
            to: directory.appendingPathComponent("diagnostic-events.jsonl"),
            atomically: true,
            encoding: .utf8
        )
        let writer = StagedBlockingDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(directory: directory, writer: writer)
        store.record(makeEvent(name: "before-clear"))
        writer.waitForWrite()

        try await store.clear()
        let cleared = try await store.readEvents()
        XCTAssertTrue(cleared.isEmpty)
        XCTAssertEqual(store.currentPendingEventCount(), 0)

        store.record(makeEvent(name: "after-clear"))
        XCTAssertEqual(store.currentPendingEventCount(), 1)
        XCTAssertEqual(store.currentStorageErrorCount(), 0)

        writer.resumeWrites()
        let recovered = try await waitForEvents(1, store: store)
        XCTAssertEqual(recovered.map(\.name), ["after-clear"])
        XCTAssertGreaterThanOrEqual(store.currentClearedDiscardCount(), 1)
        XCTAssertEqual(store.currentStorageErrorCount(), 0)
    }

    func testFileWritesAreSerializedDuringReads() async throws {
        let directory = try makeDirectory()
        let writer = ConcurrentAccessDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(directory: directory, writer: writer)

        store.record(makeEvent(name: "first"))
        writer.waitForFirstWrite()
        store.record(makeEvent(name: "second"))
        writer.assertNoSecondWriteBeforeRelease()
        let eventsDuringWrite = try await store.readEvents()
        XCTAssertTrue(eventsDuringWrite.isEmpty)
        writer.releaseFirstWrite()

        let events = try await waitForEvents(2, store: store)
        XCTAssertEqual(events.map(\.name), ["first", "second"])
        XCTAssertFalse(writer.overlapDetected)
    }

    func testRecoveryFailurePropagatesAndPreservesOriginal() async throws {
        let directory = try makeDirectory()
        let valid = try DiagnosticLogCoding.encodeLine(makeEvent(name: "valid"))
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        try (valid + "\nMALFORMED\n").write(to: file, atomically: true, encoding: .utf8)

        let store = DiagnosticFileLogStore(
            directory: directory,
            failureInjector: RewriteFailureInjector(fileName: "diagnostic-events.jsonl")
        )
        do {
            _ = try await store.readEvents()
            XCTFail("Expected recovery failure")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .recoveryFailed)
        }
        XCTAssertEqual(store.lastRecoveryReport().recoveryFailed, true)

        let original = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(original.contains("valid"))
        XCTAssertTrue(original.contains("MALFORMED"))

        let recoveredStore = DiagnosticFileLogStore(directory: directory)
        let events = try await recoveredStore.readEvents()
        XCTAssertEqual(events.map(\.name), ["valid"])
    }

    func testClearFailureIsReportedAndPreservesEvents() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(
            directory: directory,
            failureInjector: DeletionFailureInjector(fileName: "diagnostic-events.jsonl")
        )
        store.record(makeEvent(name: "survives"))
        let countedEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(countedEvents.count, 1)

        do {
            try await store.clear()
            XCTFail("Expected deletion failure")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .deletionFailed)
        }

        let events = try await store.readEvents()
        XCTAssertEqual(events.map(\.name), ["survives"])
    }

    func testFailedClearPreflightsAllLogFilesBeforeDeletion() async throws {
        let directory = try makeDirectory()
        let active = directory.appendingPathComponent("diagnostic-events.jsonl")
        let archive = directory.appendingPathComponent("diagnostic-events-1.jsonl")
        let activeLine = try DiagnosticLogCoding.encodeLine(makeEvent(name: "active")) + "\n"
        let archiveLine = try DiagnosticLogCoding.encodeLine(makeEvent(name: "archived")) + "\n"
        try activeLine.write(to: active, atomically: true, encoding: .utf8)
        try archiveLine.write(to: archive, atomically: true, encoding: .utf8)

        let store = DiagnosticFileLogStore(
            directory: directory,
            failureInjector: DeletionFailureInjector(fileName: "diagnostic-events-1.jsonl")
        )
        do {
            try await store.clear()
            XCTFail("Expected deletion failure")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .deletionFailed)
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: active.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: archive.path))
        let events = try await store.readEvents()
        XCTAssertEqual(Set(events.map(\.name)), Set(["active", "archived"]))
    }

    func testLineSizeLimitUsesExactEncodedLineBoundary() async throws {
        let directory = try makeDirectory()
        let event = DiagnosticLogEvent(
            category: .obd,
            severity: .info,
            name: "boundary",
            message: String(repeating: "m", count: 600)
        )
        let encoded = try DiagnosticLogCoding.encodeLine(event) + "\n"
        let exactLimit = encoded.utf8.count

        let acceptedStore = DiagnosticFileLogStore(directory: directory, maxLineSizeBytes: exactLimit)
        acceptedStore.record(event)
        let acceptedEvents = try await waitForEvents(1, store: acceptedStore)
        XCTAssertEqual(acceptedEvents.count, 1)

        let rejectedDirectory = try makeDirectory()
        let rejectedStore = DiagnosticFileLogStore(
            directory: rejectedDirectory,
            maxLineSizeBytes: exactLimit - 1
        )
        rejectedStore.record(event)
        try await waitUntil { rejectedStore.currentStorageErrorCount() == 1 }
        XCTAssertEqual(rejectedStore.currentStorageErrorCount(), 1)
        let rejectedEvents = try await rejectedStore.readEvents()
        XCTAssertTrue(rejectedEvents.isEmpty)
    }

    func testClearLinearizationSeparatesPreClearAndPostClearEvents() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory)
        store.record(makeEvent(name: "before-clear"))
        let beforeClearEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(beforeClearEvents.map(\.name), ["before-clear"])

        try await store.clear()
        let clearedEvents = try await store.readEvents()
        XCTAssertTrue(clearedEvents.isEmpty)

        store.record(makeEvent(name: "after-clear"))
        let afterClearEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(afterClearEvents.map(\.name), ["after-clear"])
    }

    func testConcurrentClearCallsAreDeterministic() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory)
        store.record(makeEvent(name: "cleared"))
        let countedEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(countedEvents.count, 1)

        async let first: Void = store.clear()
        async let second: Void = store.clear()
        try await first
        try await second

        let clearedEvents = try await store.readEvents()
        XCTAssertTrue(clearedEvents.isEmpty)
        store.record(makeEvent(name: "survivor"))
        let survivorEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(survivorEvents.map(\.name), ["survivor"])
    }

    func testClearDuringPublicationDiscardsPreClearEventAndKeepsPostClearEvent() async throws {
        let directory = try makeDirectory()
        let persisted = try DiagnosticLogCoding.encodeLine(makeEvent(name: "persisted"))
        try (persisted + "\n").write(
            to: directory.appendingPathComponent("diagnostic-events.jsonl"),
            atomically: true,
            encoding: .utf8
        )
        let injector = BlockingPublishInjector()
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector)

        store.record(makeEvent(name: "during-publication"))
        injector.waitForPublish()

        let clearTask = Task { try await store.clear() }
        store.record(makeEvent(name: "after-clear"))
        injector.releasePublish(fail: false)
        try await clearTask.value

        let events = try await waitForEvents(1, store: store)
        XCTAssertEqual(events.map(\.name), ["after-clear"])
    }

    func testReadDuringPublicationWaitsForCompleteSnapshot() async throws {
        let directory = try makeDirectory()
        let persisted = try DiagnosticLogCoding.encodeLine(makeEvent(name: "persisted"))
        try (persisted + "\n").write(
            to: directory.appendingPathComponent("diagnostic-events.jsonl"),
            atomically: true,
            encoding: .utf8
        )
        let injector = BlockingPublishInjector()
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector)

        store.record(makeEvent(name: "publishing"))
        injector.waitForPublish()
        let readTask = Task { try await store.readEvents() }
        injector.releasePublish(fail: false)

        let events = try await readTask.value
        XCTAssertEqual(events.map(\.name), ["persisted", "publishing"])
    }

    func testFailedClearPreservesStagedEvent() async throws {
        let directory = try makeDirectory()
        let persisted = try DiagnosticLogCoding.encodeLine(makeEvent(name: "persisted"))
        try (persisted + "\n").write(
            to: directory.appendingPathComponent("diagnostic-events.jsonl"),
            atomically: true,
            encoding: .utf8
        )
        let writer = StagedBlockingDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(
            directory: directory,
            writer: writer,
            failureInjector: DeletionFailureInjector(fileName: "diagnostic-events.jsonl")
        )
        store.record(makeEvent(name: "staged-before-failed-clear"))
        writer.waitForWrite()

        do {
            try await store.clear()
            XCTFail("Expected deletion failure")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .deletionFailed)
        }

        writer.resumeWrites()
        let events = try await waitForEvents(2, store: store)
        XCTAssertEqual(events.map(\.name), ["persisted", "staged-before-failed-clear"])
    }

    func testFailedPublicationPreservesPreviousSnapshotAndNextRecordSucceeds() async throws {
        let directory = try makeDirectory()
        let valid = try DiagnosticLogCoding.encodeLine(makeEvent(name: "valid"))
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        try (valid + "\n").write(to: file, atomically: true, encoding: .utf8)
        let injector = PublishFailureInjector(fileName: "diagnostic-events.jsonl")
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector)

        store.record(makeEvent(name: "rejected"))
        injector.waitForAttempt()
        try await waitUntil { store.currentStorageErrorCount() == 1 }
        let preserved = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(preserved.contains("rejected"))
        XCTAssertTrue(preserved.contains("valid"))

        injector.allowLaterPublishes()
        store.record(makeEvent(name: "accepted"))
        let events = try await waitForEvents(2, store: store)
        XCTAssertEqual(events.map(\.name), ["valid", "accepted"])
        let finalText = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(finalText.contains("rejected"))
        XCTAssertTrue(finalText.contains("accepted"))
    }

    func testInterruptedStagingDoesNotPublishAndIsCleanedOnRestart() async throws {
        let directory = try makeDirectory()
        let writer = InterruptedStagingWriter()
        let store = DiagnosticFileLogStore(directory: directory, writer: writer)

        store.record(makeEvent(name: "interrupted"))
        writer.waitForInterruption()

        let interruptedEvents = try await store.readEvents()
        XCTAssertTrue(interruptedEvents.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: directory.appendingPathComponent("diagnostic-events.jsonl").path
        ))

        let restarted = DiagnosticFileLogStore(directory: directory)
        let restartedEvents = try await restarted.readEvents()
        XCTAssertTrue(restartedEvents.isEmpty)
        let entries = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertTrue(entries.filter { $0.hasPrefix("diagnostic-events.pending-") }.isEmpty)
    }

    func testRecoveryAfterInterruptedPublicationRemovesTailAndStaging() async throws {
        let directory = try makeDirectory()
        let valid = try DiagnosticLogCoding.encodeLine(makeEvent(name: "valid"))
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        try (valid + "\n{\"half\":").write(to: file, atomically: true, encoding: .utf8)
        let staging = directory.appendingPathComponent("diagnostic-events.pending-crash.jsonl")
        try "unpublished".write(to: staging, atomically: true, encoding: .utf8)

        let store = DiagnosticFileLogStore(directory: directory)
        let events = try await store.readEvents()
        XCTAssertEqual(events.map(\.name), ["valid"])
        let repaired = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(repaired.contains("half"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: staging.path))
        XCTAssertTrue(store.lastRecoveryReport().partialJSONRepaired)
    }

    func testNormalSequenceAcceptsEventsMonotonically() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory, initialSequence: 7)
        for index in 0..<3 {
            store.record(makeEvent(name: "seq-\(index)"))
        }
        let events = try await waitForEvents(3, store: store)
        XCTAssertEqual(events.map(\.name), ["seq-0", "seq-1", "seq-2"])
        XCTAssertFalse(store.currentSequenceExhausted())
        XCTAssertEqual(store.currentDroppedEventCount(), 0)
    }

    func testSequenceExhaustionDropsEventAndThrowsClear() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory, initialSequence: UInt64.max)

        store.record(makeEvent(name: "maximum"))
        store.record(makeEvent(name: "rejected"))
        let maximumEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(maximumEvents.map(\.name), ["maximum"])

        XCTAssertTrue(store.currentSequenceExhausted())
        XCTAssertEqual(store.currentDroppedEventCount(), 1)
        XCTAssertEqual(store.currentStorageErrorCount(), 1)
        let persistedMaximumEvents = try await store.readEvents()
        XCTAssertEqual(persistedMaximumEvents.map(\.name), ["maximum"])

        do {
            try await store.clear()
            XCTFail("Expected sequence exhaustion")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .sequenceExhausted)
        }
        XCTAssertEqual(store.currentStorageErrorCount(), 2)
        let finalMaximumEvents = try await store.readEvents()
        XCTAssertEqual(finalMaximumEvents.map(\.name), ["maximum"])
    }

    func testSequenceBoundaryAcceptsMaximumThenExhausts() async throws {
        let directory = try makeDirectory()
        let store = DiagnosticFileLogStore(directory: directory, initialSequence: UInt64.max - 1)

        store.record(makeEvent(name: "penultimate"))
        store.record(makeEvent(name: "maximum"))
        store.record(makeEvent(name: "rejected"))
        let acceptedBoundaryEvents = try await waitForEvents(2, store: store)
        XCTAssertEqual(acceptedBoundaryEvents.map(\.name), ["penultimate", "maximum"])

        XCTAssertTrue(store.currentSequenceExhausted())
        XCTAssertEqual(store.currentDroppedEventCount(), 1)
        let boundaryEvents = try await store.readEvents()
        XCTAssertEqual(boundaryEvents.map(\.name), ["penultimate", "maximum"])
    }

    func testConcurrentRecordAndClearAtSequenceBoundary() async throws {
        let directory = try makeDirectory()
        let injector = ClearBoundaryInjector()
        let store = DiagnosticFileLogStore(
            directory: directory,
            failureInjector: injector,
            initialSequence: UInt64.max - 4
        )
        for index in 0..<4 {
            store.record(makeEvent(name: "boundary-\(index)"))
        }
        let persistedBoundaryEvents = try await waitForEvents(4, store: store)
        XCTAssertEqual(persistedBoundaryEvents.count, 4)
        for _ in 0..<4 { injector.waitForRecordStart() }

        let clearTask = Task {
            try await store.clear()
        }
        injector.waitForClearPause()
        let recordTask = Task {
            store.record(makeEvent(name: "exhausted"))
        }
        injector.waitForRecordStart()
        injector.releaseClearEnqueue()
        try await clearTask.value
        await recordTask.value

        XCTAssertTrue(store.currentSequenceExhausted())
        XCTAssertEqual(store.currentDroppedEventCount(), 1)
        let finalEvents = try await store.readEvents()
        XCTAssertTrue(finalEvents.isEmpty)
    }

    func testStorageErrorsAreReportedAsTypedValues() async throws {
        let directory = try makeDirectory()
        let valid = try DiagnosticLogCoding.encodeLine(makeEvent(name: "valid"))
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        try (valid + "\n").write(to: file, atomically: true, encoding: .utf8)
        let injector = PublishFailureInjector(fileName: "diagnostic-events.jsonl")
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector)

        store.record(makeEvent(name: "rejected"))
        injector.waitForAttempt()
        try await waitUntil { store.currentStorageErrorCount() == 1 }

        let reported = await store.nextStorageError()
        XCTAssertEqual(reported, .some(.publicationFailed))
        let nextError = await store.nextStorageError()
        XCTAssertEqual(nextError, nil)
    }

    func testClearFailureBeforeDirectorySwitchPreservesEvents() async throws {
        let directory = try makeDirectory()
        let injector = DirectoryMoveFailureInjector(directoryName: directory.lastPathComponent)
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector)
        store.record(makeEvent(name: "kept"))
        let initialEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(initialEvents.map(\.name), ["kept"])

        do {
            try await store.clear()
            XCTFail("Expected clear failure")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .deletionFailed)
        }

        let finalEvents = try await store.readEvents()
        XCTAssertEqual(finalEvents.map(\.name), ["kept"])
        XCTAssertEqual(store.currentUncleanedTombstoneCount(), 0)
    }

    func testClearDirectoryCreationFailureRollsBackAndPreservesEvents() async throws {
        let nested = try makeNestedStoreDirectory()
        let injector = DirectoryCreationFailureInjector(directoryName: "logs")
        let store = DiagnosticFileLogStore(directory: nested.logs, failureInjector: injector)
        store.record(makeEvent(name: "rolled-back"))
        let initialEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(initialEvents.map(\.name), ["rolled-back"])

        do {
            try await store.clear()
            XCTFail("Expected clear failure")
        } catch let error as DiagnosticLogStorageError {
            XCTAssertEqual(error, .deletionFailed)
        }

        let finalEvents = try await store.readEvents()
        XCTAssertEqual(finalEvents.map(\.name), ["rolled-back"])
        XCTAssertEqual(store.currentUncleanedTombstoneCount(), 0)
        XCTAssertTrue(tombstoneURLs(in: nested.root).isEmpty)
    }

    func testClearMovesDirectoryAtomicallyAndCleansTombstone() async throws {
        let nested = try makeNestedStoreDirectory()
        let store = DiagnosticFileLogStore(directory: nested.logs)
        store.record(makeEvent(name: "removed"))
        let initialEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(initialEvents.map(\.name), ["removed"])

        try await store.clear()

        let finalEvents = try await store.readEvents()
        XCTAssertTrue(finalEvents.isEmpty)
        XCTAssertEqual(store.currentUncleanedTombstoneCount(), 0)
        XCTAssertTrue(tombstoneURLs(in: nested.root).isEmpty)
    }

    func testFailedTombstoneCleanupReportsTypedErrorAndHidesOldEvents() async throws {
        let nested = try makeNestedStoreDirectory()
        let store = DiagnosticFileLogStore(
            directory: nested.logs,
            failureInjector: TombstoneCleanupFailureInjector()
        )
        store.record(makeEvent(name: "hidden"))
        let initialEvents = try await waitForEvents(1, store: store)
        XCTAssertEqual(initialEvents.map(\.name), ["hidden"])

        try await store.clear()

        let finalEvents = try await store.readEvents()
        XCTAssertTrue(finalEvents.isEmpty)
        XCTAssertEqual(store.currentUncleanedTombstoneCount(), 1)
        XCTAssertEqual(tombstoneURLs(in: nested.root).count, 1)
        let errors = store.drainStorageErrors()
        XCTAssertTrue(errors.contains(.tombstoneCleanupFailed))
    }

    func testRestartRemovesStaleTombstone() async throws {
        let nested = try makeNestedStoreDirectory()
        let tombstone = nested.root.appendingPathComponent(
            "diagnostic-events-tombstone-logs-stale",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: tombstone, withIntermediateDirectories: true)
        let staleFile = tombstone.appendingPathComponent("diagnostic-events.jsonl")
        try "{\"stale\":true}\n".write(to: staleFile, atomically: true, encoding: .utf8)
        let store = DiagnosticFileLogStore(directory: nested.logs)

        try await waitUntil {
            !FileManager.default.fileExists(atPath: tombstone.path) && store.currentUncleanedTombstoneCount() == 0
        }

        let events = try await store.readEvents()
        XCTAssertTrue(events.isEmpty)
        XCTAssertTrue(tombstoneURLs(in: nested.root).isEmpty)
    }

    func testRestartPreservesOtherStoreTombstone() async throws {
        let nested = try makeNestedStoreDirectory()
        let own = nested.root.appendingPathComponent(
            "diagnostic-events-tombstone-logs-stale",
            isDirectory: true
        )
        let other = nested.root.appendingPathComponent(
            "diagnostic-events-tombstone-other-stale",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        let store = DiagnosticFileLogStore(directory: nested.logs)

        try await waitUntil { !FileManager.default.fileExists(atPath: own.path) }

        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
        XCTAssertEqual(store.currentUncleanedTombstoneCount(), 0)
    }

    func testRetentionMetadataFailureKeepsFreshFileAndReportsTypedError() async throws {
        let directory = try makeDirectory()
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        let line = try DiagnosticLogCoding.encodeLine(makeEvent(name: "fresh"))
        try (line + "\n").write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: file.path)
        let injector = MetadataReadFailureInjector(fileName: file.lastPathComponent)
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector, retentionDays: 1)

        let events = try await store.readEvents()

        XCTAssertEqual(events.map(\.name), ["fresh"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        XCTAssertEqual(store.drainStorageErrors(), [.retentionFailed])
    }

    func testRetentionDeletionFailureKeepsExpiredFileAndReportsTypedError() async throws {
        let directory = try makeDirectory()
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        let line = try DiagnosticLogCoding.encodeLine(makeEvent(name: "expired"))
        try (line + "\n").write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: file.path)
        let injector = RetentionDeletionFailureInjector(fileName: file.lastPathComponent)
        let store = DiagnosticFileLogStore(directory: directory, failureInjector: injector, retentionDays: 1)

        let events = try await store.readEvents()

        XCTAssertEqual(events.map(\.name), ["expired"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        XCTAssertEqual(store.drainStorageErrors(), [.retentionFailed])
    }

    func testRotationMetadataFailureDoesNotDropEvent() async throws {
        let directory = try makeDirectory()
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        let seed = try DiagnosticLogCoding.encodeLine(makeEvent(name: "seed"))
        try (seed + "\n").write(to: file, atomically: true, encoding: .utf8)
        let injector = RotationMetadataFailureInjector(fileName: file.lastPathComponent)
        let store = DiagnosticFileLogStore(
            directory: directory,
            failureInjector: injector,
            maxFileSizeBytes: 16
        )

        store.record(makeEvent(name: "after"))
        let events = try await waitForEvents(2, store: store)

        XCTAssertEqual(events.map(\.name), ["seed", "after"])
        XCTAssertEqual(store.currentDroppedEventCount(), 0)
    }

    func testStorageErrorQueueIsBounded() async throws {
        let directory = try makeDirectory()
        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        let line = try DiagnosticLogCoding.encodeLine(makeEvent(name: "stalled"))
        try (line + "\n").write(to: file, atomically: true, encoding: .utf8)
        let store = DiagnosticFileLogStore(
            directory: directory,
            failureInjector: PublishFailureInjector(fileName: file.lastPathComponent)
        )
        for index in 0..<270 {
            store.record(makeEvent(name: "overflow-\(index)"))
        }

        try await waitUntil({
            store.currentDroppedEventCount() >= 270 && store.currentStorageErrorCount() == 270
        }, iterations: 1_500)

        let errors = store.drainStorageErrors()
        XCTAssertEqual(errors.count, 256)
        XCTAssertEqual(store.currentStorageErrorCount(), 270)
        let nextError = await store.nextStorageError()
        XCTAssertEqual(nextError, nil)
    }
}
