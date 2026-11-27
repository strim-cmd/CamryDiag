import Foundation
import Combine
@testable import CamryDiag

final class FakeDiagnosticSession: DiagnosticSession, @unchecked Sendable {
    private let lock = NSLock()
    private let subject = PassthroughSubject<DiagnosticConnectionState, Never>()
    private var responses: [String: Result<String, Error>] = [:]
    private var queuedUnsolicitedResponses: [String: [String]] = [:]
    private var availableUnsolicitedFrames: [String] = []
    private var connectResult: Result<Void, Error> = .success(())
    private var initializeResult: Result<ELMInitializationReport, Error> = .success(
        ELMInitializationFixtures.successfulReport()
    )
    private var observedConnectCalls: [(host: String, port: UInt16)] = []
    private var observedCommands: [String] = []
    private var observedDisconnectCount = 0

    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        subject.eraseToAnyPublisher()
    }

    var connectCalls: [(host: String, port: UInt16)] {
        lock.lock()
        defer { lock.unlock() }
        return observedConnectCalls
    }

    var sentCommands: [String] {
        lock.lock()
        defer { lock.unlock() }
        return observedCommands
    }

    var disconnectCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return observedDisconnectCount
    }

    func emitState(isConnected: Bool, status: String) {
        subject.send(DiagnosticConnectionState(isConnected: isConnected, status: status))
    }

    func setResponse(_ response: String, for command: String) {
        lock.lock()
        responses[command] = .success(response)
        lock.unlock()
    }

    func setError(_ error: Error, for command: String) {
        lock.lock()
        responses[command] = .failure(error)
        lock.unlock()
    }

    func setUnsolicitedFrames(_ frames: [String], for command: String) {
        lock.lock()
        queuedUnsolicitedResponses[command] = frames
        lock.unlock()
    }

    func setConnectResult(_ result: Result<Void, Error>) {
        lock.lock()
        connectResult = result
        lock.unlock()
    }

    func setInitializeResult(_ result: Result<ELMInitializationReport, Error>) {
        lock.lock()
        initializeResult = result
        lock.unlock()
    }

    func connect(host: String, port: UInt16) async throws {
        lock.lock()
        observedConnectCalls.append((host, port))
        let result = connectResult
        lock.unlock()
        try result.get()
    }

    func disconnect() async {
        lock.lock()
        observedDisconnectCount += 1
        lock.unlock()
    }

    func initialize() async throws -> ELMInitializationReport {
        lock.lock()
        let result = initializeResult
        lock.unlock()
        return try result.get()
    }

    func send(_ command: String) async throws -> String {
        lock.lock()
        observedCommands.append(command)
        let result = responses[command] ?? .failure(ELMError.emptyResponse)
        let newFrames = queuedUnsolicitedResponses.removeValue(forKey: command) ?? []
        availableUnsolicitedFrames.append(contentsOf: newFrames)
        lock.unlock()
        return try result.get()
    }

    func takeUnsolicitedFrames(after command: String) async -> [String] {
        lock.lock()
        let frames = availableUnsolicitedFrames
        availableUnsolicitedFrames.removeAll()
        lock.unlock()
        return frames
    }
}
