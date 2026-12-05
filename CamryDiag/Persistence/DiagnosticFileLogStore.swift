import Foundation

protocol DiagnosticLogWriting {
    func writeLine(_ line: String, to url: URL) throws
}

final class DiagnosticFileLogWriter: DiagnosticLogWriting, @unchecked Sendable {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func writeLine(_ line: String, to url: URL) throws {
        guard let data = line.data(using: .utf8) else {
            throw DiagnosticLogStorageError.encodingFailed
        }
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            throw DiagnosticLogStorageError.writeFailed
        }
    }
}

enum DiagnosticLogStorageError: Error, LocalizedError, Equatable, Sendable {
    case directoryUnavailable
    case encodingFailed
    case writeFailed
    case recoveryFailed
    case deletionFailed
    case retentionFailed
    case tombstoneCleanupFailed
    case sequenceExhausted
    case publicationFailed

    var errorDescription: String? {
        switch self {
        case .directoryUnavailable: return "Недоступен каталог локального журнала."
        case .encodingFailed: return "Не удалось закодировать событие журнала."
        case .writeFailed: return "Не удалось записать событие журнала."
        case .recoveryFailed: return "Не удалось восстановить файл журнала."
        case .deletionFailed: return "Не удалось удалить файлы локального журнала."
        case .retentionFailed: return "Не удалось проверить или удалить устаревшие файлы журнала."
        case .tombstoneCleanupFailed: return "Не удалось полностью удалить старый каталог журнала после очистки."
        case .sequenceExhausted: return "Исчерпан ресурс последовательных номеров журнала."
        case .publicationFailed: return "Не удалось опубликовать событие журнала."
        }
    }
}

protocol DiagnosticFileOperationFailing: Sendable {
    func shouldFailRewrite(at url: URL) -> Bool
    func shouldFailDeletion(at url: URL) -> Bool
    func shouldFailPublish(at url: URL) -> Bool
    func shouldFailMetadataRead(at url: URL) -> Bool
    func shouldFailRetentionDeletion(at url: URL) -> Bool
    func shouldFailRotationMetadata(at url: URL) -> Bool
    func shouldFailDirectoryMove(at url: URL) -> Bool
    func shouldFailDirectoryCreation(at url: URL) -> Bool
    func shouldFailTombstoneCleanup(at url: URL) -> Bool
    func willAcquireRecordLock()
    func willEnqueueClear()
}

extension DiagnosticFileOperationFailing {
    func shouldFailMetadataRead(at url: URL) -> Bool { false }
    func shouldFailRetentionDeletion(at url: URL) -> Bool { false }
    func shouldFailRotationMetadata(at url: URL) -> Bool { false }
    func shouldFailDirectoryMove(at url: URL) -> Bool { false }
    func shouldFailDirectoryCreation(at url: URL) -> Bool { false }
    func shouldFailTombstoneCleanup(at url: URL) -> Bool { false }
    func willAcquireRecordLock() {}
    func willEnqueueClear() {}
}

struct DiagnosticFileOperationsAlwaysSucceed: DiagnosticFileOperationFailing {
    func shouldFailRewrite(at url: URL) -> Bool { false }
    func shouldFailDeletion(at url: URL) -> Bool { false }
    func shouldFailPublish(at url: URL) -> Bool { false }
}

struct DiagnosticLogRecoveryReport: Equatable, Sendable {
    var repairedFileCount = 0
    var droppedFragmentCount = 0
    var droppedOversizedLineCount = 0
    var truncatedUTF8TailRepaired = false
    var partialJSONRepaired = false
    var recoveryFailed = false
}

final class DiagnosticFileLogStore: DiagnosticEventLogging, DiagnosticLogReading, @unchecked Sendable {
    private static let fileName = "diagnostic-events.jsonl"
    private static let filePrefix = "diagnostic-events"
    private static let stagingPrefix = "diagnostic-events.pending-"
    private static let tombstonePrefix = "diagnostic-events-tombstone-"
    private static let maxStorageErrors = 256

    private let directory: URL
    private let fileManager: FileManager
    private let writer: DiagnosticLogWriting
    private let failureInjector: DiagnosticFileOperationFailing
    private let maxFileSizeBytes: Int
    private let maxArchivedFiles: Int
    private let retentionDays: Int
    private let maxRecords: Int
    private let maxPendingEvents: Int
    private let maxLineSizeBytes: Int
    private let coordinationQueue = DispatchQueue(label: "CamryDiag.DiagnosticLogStore.Coordination", qos: .utility)
    private let writerQueue = DispatchQueue(label: "CamryDiag.DiagnosticLogStore.Writer", qos: .utility)
    private let lock = NSLock()

    private var storageErrorCount = 0
    private var storageErrors: [DiagnosticLogStorageError] = []
    private var pendingEntries: [PendingEntry] = []
    private var writerScheduled = false
    private var droppedEventCount = 0
    private var clearedDiscardCount = 0
    private var nextSequence: UInt64
    private var lastClearedSequence: UInt64 = 0
    private var clearDepth = 0
    private var clearEpoch: UInt64 = 0
    private var deferredCommits: [DeferredCommit] = []
    private var pendingTombstones: [URL] = []
    private var recoveryReport = DiagnosticLogRecoveryReport()

    private struct PendingEntry {
        let event: DiagnosticLogEvent
        let sequence: UInt64
    }

    private struct DeferredCommit {
        let entry: PendingEntry
        let line: String
        let stagingURL: URL
    }

    private struct FileRecoveryResult {
        var didRewrite = false
        var droppedFragmentCount = 0
        var droppedOversizedLineCount = 0
        var truncatedUTF8TailRepaired = false
        var partialJSONRepaired = false
    }

    init(
        directory: URL? = nil,
        fileManager: FileManager = .default,
        writer: DiagnosticLogWriting? = nil,
        failureInjector: DiagnosticFileOperationFailing = DiagnosticFileOperationsAlwaysSucceed(),
        maxFileSizeBytes: Int = 1_000_000,
        maxArchivedFiles: Int = 3,
        retentionDays: Int = 7,
        maxRecords: Int = 20_000,
        maxPendingEvents: Int = 512,
        maxLineSizeBytes: Int = 64 * 1024,
        initialSequence: UInt64 = 1
    ) {
        self.directory = directory ?? Self.defaultDirectory(fileManager: fileManager)
        self.fileManager = fileManager
        self.writer = writer ?? DiagnosticFileLogWriter(fileManager: fileManager)
        self.failureInjector = failureInjector
        self.maxFileSizeBytes = max(16, maxFileSizeBytes)
        self.maxArchivedFiles = max(0, maxArchivedFiles)
        self.retentionDays = max(0, retentionDays)
        self.maxRecords = max(1, maxRecords)
        self.maxPendingEvents = max(1, maxPendingEvents)
        self.maxLineSizeBytes = max(256, maxLineSizeBytes)
        self.nextSequence = initialSequence
        do {
            try ensureDirectoryLocked()
        } catch {
            noteStorageError((error as? DiagnosticLogStorageError) ?? .directoryUnavailable)
        }
        removeStagingFilesLocked()
        coordinationQueue.async { [self] in
            recoverTombstones()
        }
    }

    func record(_ event: DiagnosticLogEvent) {
        let sequence: UInt64
        let shouldStartWriter: Bool
        failureInjector.willAcquireRecordLock()
        lock.lock()
        guard nextSequence != 0 else {
            droppedEventCount += 1
            noteStorageErrorLocked(.sequenceExhausted)
            lock.unlock()
            return
        }
        sequence = nextSequence
        nextSequence = sequence == UInt64.max ? 0 : sequence + 1
        if pendingEntries.count < maxPendingEvents {
            pendingEntries.append(PendingEntry(event: event, sequence: sequence))
        } else if event.severity == .error || event.severity == .warning {
            if let lowPriorityIndex = pendingEntries.firstIndex(where: {
                Self.severityRank($0.event.severity) < Self.severityRank(event.severity)
            }) {
                pendingEntries.remove(at: lowPriorityIndex)
                pendingEntries.append(PendingEntry(event: event, sequence: sequence))
                droppedEventCount += 1
            } else {
                droppedEventCount += 1
            }
        } else {
            droppedEventCount += 1
        }
        shouldStartWriter = !writerScheduled
        if shouldStartWriter { writerScheduled = true }
        lock.unlock()

        if shouldStartWriter {
            writerQueue.async { [self] in
                drainPendingEvents()
            }
        }
    }

    func readEvents() async throws -> [DiagnosticLogEvent] {
        try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            coordinationQueue.async { [self] in
                do {
                    let events = try readEventsLocked()
                    continuation.resume(returning: events)
                } catch {
                    noteRecoveryFailure()
                    continuation.resume(throwing: error)
                }
            }
            lock.unlock()
        }
    }

    func clear() async throws {
        let sequence: UInt64
        lock.lock()
        guard nextSequence != 0 else {
            lock.unlock()
            noteStorageError(.sequenceExhausted)
            throw DiagnosticLogStorageError.sequenceExhausted
        }
        sequence = nextSequence
        nextSequence = sequence == UInt64.max ? 0 : sequence + 1
        clearDepth += 1
        clearEpoch &+= 1
        try await withCheckedThrowingContinuation { continuation in
            coordinationQueue.async { [self] in
                do {
                    try clearLocked(sequence: sequence)
                    continuation.resume(returning: ())
                } catch {
                    finishClear(succeeded: false, sequence: sequence)
                    noteStorageError(.deletionFailed)
                    continuation.resume(throwing: error)
                }
            }
            lock.unlock()
            failureInjector.willEnqueueClear()
        }
    }

    private static func severityRank(_ severity: DiagnosticLogSeverity) -> Int {
        switch severity {
        case .debug: return 0
        case .info: return 1
        case .warning: return 2
        case .error: return 3
        }
    }

    func currentStorageErrorCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return storageErrorCount
    }

    func nextStorageError() async -> DiagnosticLogStorageError? {
        lock.lock()
        defer { lock.unlock() }
        guard !storageErrors.isEmpty else { return nil }
        return storageErrors.removeFirst()
    }

    func drainStorageErrors() -> [DiagnosticLogStorageError] {
        lock.lock()
        defer { lock.unlock() }
        let errors = storageErrors
        storageErrors.removeAll()
        return errors
    }

    func currentDroppedEventCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return droppedEventCount
    }

    func currentClearedDiscardCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return clearedDiscardCount
    }

    func currentPendingEventCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return pendingEntries.count
    }

    func currentSequenceExhausted() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return nextSequence == 0
    }

    func currentUncleanedTombstoneCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return pendingTombstones.count
    }

    func lastRecoveryReport() -> DiagnosticLogRecoveryReport {
        lock.lock()
        defer { lock.unlock() }
        return recoveryReport
    }

    private static func defaultDirectory(fileManager: FileManager) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("CamryDiag/DiagnosticLogs", isDirectory: true)
    }

    private var currentFileURL: URL {
        directory.appendingPathComponent(Self.fileName, isDirectory: false)
    }

    private func archiveURL(_ index: Int) -> URL {
        directory.appendingPathComponent("\(Self.filePrefix)-\(index).jsonl", isDirectory: false)
    }

    private func stagingURL() -> URL {
        directory.appendingPathComponent("\(Self.stagingPrefix)\(UUID().uuidString).jsonl", isDirectory: false)
    }

    private func drainPendingEvents() {
        while true {
            let entry: PendingEntry
            lock.lock()
            guard let next = pendingEntries.first else {
                writerScheduled = false
                lock.unlock()
                return
            }
            if next.sequence <= lastClearedSequence {
                pendingEntries.removeFirst()
                clearedDiscardCount += 1
                lock.unlock()
                continue
            }
            if clearDepth > 0 {
                writerScheduled = false
                lock.unlock()
                return
            }
            entry = next
            pendingEntries.removeFirst()
            let epochAtPop = clearEpoch
            lock.unlock()

            let stagedURL = stagingURL()
            do {
                let line = try encodedLine(for: entry.event)
                try writer.writeLine(line, to: stagedURL)
                coordinationQueue.async { [self] in
                    commit(entry, line: line, stagingURL: stagedURL)
                }
                return
            } catch {
                removeItem(at: stagedURL)
                lock.lock()
                let isPreClear = entry.sequence <= lastClearedSequence
                let requeueForPendingClear = clearDepth > 0
                let shouldRequeue = !isPreClear && (requeueForPendingClear || clearEpoch != epochAtPop)
                if shouldRequeue {
                    pendingEntries.insert(PendingEntry(event: entry.event, sequence: entry.sequence), at: 0)
                    writerScheduled = false
                } else if isPreClear {
                    clearedDiscardCount += 1
                } else {
                    noteStorageErrorLocked((error as? DiagnosticLogStorageError) ?? .writeFailed)
                    droppedEventCount += 1
                }
                lock.unlock()
                if !shouldRequeue || !requeueForPendingClear {
                    finishWriteCycle()
                }
                return
            }
        }
    }

    private func commit(_ deferred: DeferredCommit) {
        commit(deferred.entry, line: deferred.line, stagingURL: deferred.stagingURL)
    }

    private func commit(_ entry: PendingEntry, line: String, stagingURL: URL) {
        defer { finishWriteCycle() }
        lock.lock()
        if entry.sequence <= lastClearedSequence {
            lock.unlock()
            removeItem(at: stagingURL)
            lock.lock()
            clearedDiscardCount += 1
            lock.unlock()
            return
        }
        if clearDepth > 0 {
            deferredCommits.append(DeferredCommit(entry: entry, line: line, stagingURL: stagingURL))
            lock.unlock()
            return
        }
        lock.unlock()

        do {
            try ensureDirectoryLocked()
            let report = try recoverAllFilesLocked()
            noteRecoveryReport(report)
            pruneExpiredFilesLocked()
            if shouldRotateLocked(incomingBytes: line.utf8.count) {
                try rotateLocked()
            }
            try publishStagedLineLocked(stagingURL, to: currentFileURL)
            removeItem(at: stagingURL)
        } catch {
            removeItem(at: stagingURL)
            noteStorageFailure((error as? DiagnosticLogStorageError) ?? .writeFailed, droppedEvents: 1)
        }
    }

    private func finishWriteCycle() {
        lock.lock()
        writerScheduled = false
        let shouldStartWriter = !pendingEntries.isEmpty
        if shouldStartWriter { writerScheduled = true }
        lock.unlock()
        if shouldStartWriter {
            writerQueue.async { [self] in
                drainPendingEvents()
            }
        }
    }

    private func encodedLine(for event: DiagnosticLogEvent) throws -> String {
        let line = try DiagnosticLogCoding.encodeLine(event) + "\n"
        guard line.utf8.count <= maxLineSizeBytes else {
            throw DiagnosticLogStorageError.writeFailed
        }
        return line
    }

    private func ensureDirectoryLocked() throws {
        if !fileManager.fileExists(atPath: directory.path) {
            do {
                try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            } catch {
                throw DiagnosticLogStorageError.directoryUnavailable
            }
        }
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw DiagnosticLogStorageError.directoryUnavailable
        }
    }

    private func publishStagedLineLocked(_ stagingURL: URL, to url: URL) throws {
        let staged: Data
        do {
            staged = try Data(contentsOf: stagingURL)
        } catch {
            throw DiagnosticLogStorageError.writeFailed
        }
        guard !staged.isEmpty else { throw DiagnosticLogStorageError.writeFailed }

        var snapshot: Data
        if fileManager.fileExists(atPath: url.path) {
            do {
                snapshot = try Data(contentsOf: url)
            } catch {
                throw DiagnosticLogStorageError.writeFailed
            }
        } else {
            snapshot = Data()
        }
        if !snapshot.isEmpty && snapshot.last != 0x0A {
            snapshot.append(0x0A)
        }
        snapshot.append(staged)
        guard !failureInjector.shouldFailPublish(at: url) else {
            throw DiagnosticLogStorageError.publicationFailed
        }
        do {
            try snapshot.write(to: url, options: .atomic)
        } catch {
            throw DiagnosticLogStorageError.writeFailed
        }
    }

    private func shouldRotateLocked(incomingBytes: Int) -> Bool {
        guard let size = fileSizeLocked(currentFileURL) else { return false }
        return size + incomingBytes > maxFileSizeBytes
    }

    private func fileSizeLocked(_ url: URL) -> Int? {
        guard !failureInjector.shouldFailRotationMetadata(at: url) else { return nil }
        do {
            let attributes = try fileManager.attributesOfItem(atPath: url.path)
            return attributes[.size] as? Int
        } catch {
            return nil
        }
    }

    private func rotateLocked() throws {
        guard fileManager.fileExists(atPath: currentFileURL.path) else { return }
        if maxArchivedFiles == 0 {
            do {
                try fileManager.removeItem(at: currentFileURL)
            } catch {
                throw DiagnosticLogStorageError.writeFailed
            }
            return
        }

        let oldest = archiveURL(maxArchivedFiles)
        do {
            if fileManager.fileExists(atPath: oldest.path) {
                try fileManager.removeItem(at: oldest)
            }
            if maxArchivedFiles > 1 {
                for index in stride(from: maxArchivedFiles - 1, through: 1, by: -1) {
                    let source = archiveURL(index)
                    guard fileManager.fileExists(atPath: source.path) else { continue }
                    try fileManager.moveItem(at: source, to: archiveURL(index + 1))
                }
            }
            try fileManager.moveItem(at: currentFileURL, to: archiveURL(1))
        } catch {
            throw DiagnosticLogStorageError.writeFailed
        }
    }

    private func readEventsLocked() throws -> [DiagnosticLogEvent] {
        try ensureDirectoryLocked()
        pruneExpiredFilesLocked()
        let report = try recoverAllFilesLocked()
        noteRecoveryReport(report)
        var events: [DiagnosticLogEvent] = []
        for url in orderedFileURLs() {
            events.append(contentsOf: try readEventsFromFileLocked(url))
        }
        let cutoff = Date().addingTimeInterval(-Double(retentionDays) * 24 * 60 * 60)
        events = events.filter { $0.timestamp >= cutoff }
        if events.count > maxRecords {
            return Array(events.suffix(maxRecords))
        }
        return events
    }

    private func orderedFileURLs() -> [URL] {
        var urls: [URL] = []
        guard maxArchivedFiles > 0 else {
            if fileManager.fileExists(atPath: currentFileURL.path) { urls.append(currentFileURL) }
            return urls
        }
        for index in stride(from: maxArchivedFiles, through: 1, by: -1) {
            let url = archiveURL(index)
            if fileManager.fileExists(atPath: url.path) { urls.append(url) }
        }
        if fileManager.fileExists(atPath: currentFileURL.path) { urls.append(currentFileURL) }
        return urls
    }

    private func recoverAllFilesLocked() throws -> DiagnosticLogRecoveryReport {
        var report = DiagnosticLogRecoveryReport()
        for url in orderedFileURLs() {
            let result = try repairFileLocked(url)
            if result.didRewrite { report.repairedFileCount += 1 }
            report.droppedFragmentCount += result.droppedFragmentCount
            report.droppedOversizedLineCount += result.droppedOversizedLineCount
            report.truncatedUTF8TailRepaired = report.truncatedUTF8TailRepaired || result.truncatedUTF8TailRepaired
            report.partialJSONRepaired = report.partialJSONRepaired || result.partialJSONRepaired
        }
        return report
    }

    private func repairFileLocked(_ url: URL) throws -> FileRecoveryResult {
        guard fileManager.fileExists(atPath: url.path) else { return FileRecoveryResult() }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw DiagnosticLogStorageError.recoveryFailed
        }
        let hasTrailingNewline = data.last == 0x0A
        var segments: [Data] = []
        var segmentStart = data.startIndex
        for index in data.indices where data[index] == 0x0A {
            segments.append(Data(data[segmentStart..<index]))
            segmentStart = data.index(after: index)
        }
        segments.append(Data(data[segmentStart...]))
        var validLines: [String] = []
        var result = FileRecoveryResult()

        for (index, segment) in segments.enumerated() {
            if segment.isEmpty { continue }
            let isTail = index == segments.count - 1 && !hasTrailingNewline
            if segment.count > maxLineSizeBytes {
                result.droppedOversizedLineCount += 1
                result.didRewrite = true
                continue
            }
            guard let line = String(data: segment, encoding: .utf8) else {
                result.droppedFragmentCount += 1
                result.didRewrite = true
                result.truncatedUTF8TailRepaired = result.truncatedUTF8TailRepaired || isTail
                continue
            }
            guard let event = try? DiagnosticLogCoding.decode(line: line),
                  let sanitized = try? DiagnosticLogCoding.encodeLine(event) else {
                result.droppedFragmentCount += 1
                result.didRewrite = true
                result.partialJSONRepaired = result.partialJSONRepaired || Self.isPartialJSONFragment(line)
                continue
            }
            validLines.append(sanitized)
        }

        if result.didRewrite {
            guard !failureInjector.shouldFailRewrite(at: url) else {
                throw DiagnosticLogStorageError.recoveryFailed
            }
            let rebuilt = validLines.isEmpty ? Data() : Data((validLines.joined(separator: "\n") + "\n").utf8)
            do {
                try rebuilt.write(to: url, options: .atomic)
            } catch {
                throw DiagnosticLogStorageError.recoveryFailed
            }
        }
        return result
    }

    private static func isPartialJSONFragment(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return trimmed.hasPrefix("{") || trimmed.hasPrefix("[") || trimmed.hasSuffix(":")
    }

    private func readEventsFromFileLocked(_ url: URL) throws -> [DiagnosticLogEvent] {
        guard fileManager.fileExists(atPath: url.path) else { return [] }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw DiagnosticLogStorageError.recoveryFailed
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw DiagnosticLogStorageError.recoveryFailed
        }
        var events: [DiagnosticLogEvent] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) where !line.isEmpty {
            guard let event = try? DiagnosticLogCoding.decode(line: String(line)) else { continue }
            events.append(event)
        }
        return events
    }

    private func pruneExpiredFilesLocked() {
        let entries: [URL]
        do {
            entries = try fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )
        } catch {
            noteStorageError(.retentionFailed)
            return
        }
        let cutoff = Date().addingTimeInterval(-Double(retentionDays) * 24 * 60 * 60)
        for url in entries where Self.isLogFile(url) {
            guard !failureInjector.shouldFailMetadataRead(at: url) else {
                noteStorageError(.retentionFailed)
                continue
            }
            let modified: Date?
            do {
                modified = try url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            } catch {
                noteStorageError(.retentionFailed)
                continue
            }
            guard let modified else {
                noteStorageError(.retentionFailed)
                continue
            }
            guard modified < cutoff else { continue }
            guard !failureInjector.shouldFailRetentionDeletion(at: url) else {
                noteStorageError(.retentionFailed)
                continue
            }
            do {
                try fileManager.removeItem(at: url)
            } catch {
                noteStorageError(.retentionFailed)
            }
        }
    }

    private static func isLogFile(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        guard url.pathExtension == "jsonl" else { return false }
        return name == fileName || (name.hasPrefix(filePrefix + "-") && !name.hasPrefix(stagingPrefix))
    }

    private func clearLocked(sequence: UInt64) throws {
        guard fileManager.fileExists(atPath: directory.path) else {
            finishClear(succeeded: true, sequence: sequence)
            return
        }
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw DiagnosticLogStorageError.deletionFailed
        }

        let entries: [URL]
        do {
            entries = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        } catch {
            throw DiagnosticLogStorageError.deletionFailed
        }
        let logFiles = entries.filter { Self.isLogFile($0) }
        guard !logFiles.contains(where: { failureInjector.shouldFailDeletion(at: $0) }) else {
            throw DiagnosticLogStorageError.deletionFailed
        }
        guard !failureInjector.shouldFailDirectoryMove(at: directory) else {
            throw DiagnosticLogStorageError.deletionFailed
        }

        let tombstone = tombstoneURL()
        do {
            try fileManager.moveItem(at: directory, to: tombstone)
        } catch {
            throw DiagnosticLogStorageError.deletionFailed
        }

        do {
            try createWorkingDirectory()
        } catch {
            do {
                try fileManager.moveItem(at: tombstone, to: directory)
            } catch {
                do {
                    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
                } catch {
                    noteStorageError(.directoryUnavailable)
                }
                restoreStagingFiles(from: tombstone)
                registerPendingTombstone(tombstone)
                finishClear(succeeded: true, sequence: sequence)
                return
            }
            throw DiagnosticLogStorageError.deletionFailed
        }

        restoreStagingFiles(from: tombstone)
        guard !failureInjector.shouldFailTombstoneCleanup(at: tombstone) else {
            registerPendingTombstone(tombstone)
            finishClear(succeeded: true, sequence: sequence)
            return
        }
        do {
            try fileManager.removeItem(at: tombstone)
        } catch {
            registerPendingTombstone(tombstone)
        }
        finishClear(succeeded: true, sequence: sequence)
    }

    private func tombstoneURL() -> URL {
        directory.deletingLastPathComponent().appendingPathComponent(
            "\(Self.tombstonePrefix)\(directory.lastPathComponent)-\(UUID().uuidString)",
            isDirectory: true
        )
    }

    private static func isTombstoneDirectory(_ url: URL, for directory: URL) -> Bool {
        url.lastPathComponent.hasPrefix("\(tombstonePrefix)\(directory.lastPathComponent)-")
    }

    private func createWorkingDirectory() throws {
        guard !failureInjector.shouldFailDirectoryCreation(at: directory) else {
            throw DiagnosticLogStorageError.directoryUnavailable
        }
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw DiagnosticLogStorageError.directoryUnavailable
        }
    }

    private func restoreStagingFiles(from tombstone: URL) {
        let entries: [URL]
        do {
            entries = try fileManager.contentsOfDirectory(at: tombstone, includingPropertiesForKeys: nil)
        } catch {
            noteStorageError(.writeFailed)
            return
        }
        for url in entries where url.lastPathComponent.hasPrefix(Self.stagingPrefix) {
            let destination = directory.appendingPathComponent(url.lastPathComponent, isDirectory: false)
            do {
                try fileManager.moveItem(at: url, to: destination)
            } catch {
                noteStorageError(.writeFailed)
            }
        }
    }

    private func registerPendingTombstone(_ url: URL) {
        lock.lock()
        if !pendingTombstones.contains(url) {
            pendingTombstones.append(url)
        }
        noteStorageErrorLocked(.tombstoneCleanupFailed)
        lock.unlock()
    }

    private func recoverTombstones() {
        let parent = directory.deletingLastPathComponent()
        let entries: [URL]
        do {
            entries = try fileManager.contentsOfDirectory(
                at: parent,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
        } catch {
            noteStorageError(.tombstoneCleanupFailed)
            return
        }
        for url in entries where Self.isTombstoneDirectory(url, for: directory) {
            guard !failureInjector.shouldFailTombstoneCleanup(at: url) else {
                registerPendingTombstone(url)
                continue
            }
            do {
                try fileManager.removeItem(at: url)
                clearPendingTombstone(url)
            } catch {
                registerPendingTombstone(url)
            }
        }
    }

    private func clearPendingTombstone(_ url: URL) {
        lock.lock()
        pendingTombstones.removeAll { $0 == url }
        lock.unlock()
    }

    private func finishClear(succeeded: Bool, sequence: UInt64) {
        lock.lock()
        clearDepth = max(0, clearDepth - 1)
        if succeeded {
            lastClearedSequence = max(lastClearedSequence, sequence)
        }
        let shouldProcessDeferred = clearDepth == 0
        let deferred = shouldProcessDeferred ? deferredCommits : []
        if shouldProcessDeferred {
            deferredCommits.removeAll()
        }
        lock.unlock()

        guard shouldProcessDeferred else { return }
        for item in deferred.sorted(by: { $0.entry.sequence < $1.entry.sequence }) {
            coordinationQueue.async { [self] in
                commit(item)
            }
        }
        finishWriteCycle()
    }

    private func removeStagingFilesLocked() {
        let entries: [URL]
        do {
            entries = try fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
        } catch {
            noteStorageError(.writeFailed)
            return
        }
        for url in entries where url.lastPathComponent.hasPrefix(Self.stagingPrefix) {
            do {
                try fileManager.removeItem(at: url)
            } catch {
                noteStorageError(.writeFailed)
            }
        }
    }

    private func removeItem(at url: URL) {
        try? fileManager.removeItem(at: url)
    }

    private func noteRecoveryReport(_ report: DiagnosticLogRecoveryReport) {
        lock.lock()
        recoveryReport = report
        lock.unlock()
    }

    private func noteRecoveryFailure() {
        lock.lock()
        noteStorageErrorLocked(.recoveryFailed)
        recoveryReport.recoveryFailed = true
        lock.unlock()
    }

    private func noteStorageFailure(_ error: DiagnosticLogStorageError, droppedEvents: Int) {
        lock.lock()
        noteStorageErrorLocked(error)
        droppedEventCount += droppedEvents
        lock.unlock()
    }

    private func noteStorageError(_ error: DiagnosticLogStorageError) {
        lock.lock()
        noteStorageErrorLocked(error)
        lock.unlock()
    }

    private func noteStorageErrorLocked(_ error: DiagnosticLogStorageError) {
        storageErrorCount += 1
        storageErrors.append(error)
        if storageErrors.count > Self.maxStorageErrors {
            storageErrors.removeFirst(storageErrors.count - Self.maxStorageErrors)
        }
    }
}
