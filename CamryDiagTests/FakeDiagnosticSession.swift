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
    private var observedCommandCorrelations: [DiagnosticCorrelation?] = []
    private var observedConnectCorrelations: [DiagnosticCorrelation?] = []
    private var observedInitializeCorrelations: [DiagnosticCorrelation?] = []
    private var observedDisconnectCount = 0
    private var suspendedSendCommand: String?
    private var pendingSend: CheckedContinuation<String, Error>?
    private var suspendedSendActive = false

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

    var commandCorrelations: [DiagnosticCorrelation?] {
        lock.lock()
        defer { lock.unlock() }
        return observedCommandCorrelations
    }

    var connectCorrelations: [DiagnosticCorrelation?] {
        lock.lock()
        defer { lock.unlock() }
        return observedConnectCorrelations
    }

    var initializeCorrelations: [DiagnosticCorrelation?] {
        lock.lock()
        defer { lock.unlock() }
        return observedInitializeCorrelations
    }

    var isSendSuspended: Bool {
        lock.lock()
        defer { lock.unlock() }
        return suspendedSendActive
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

    func suspendNextSend(for command: String) {
        lock.lock()
        suspendedSendCommand = command
        lock.unlock()
    }

    func completeSuspendedSend(_ result: Result<String, Error>) {
        lock.lock()
        guard let continuation = pendingSend else {
            lock.unlock()
            return
        }
        pendingSend = nil
        suspendedSendActive = false
        lock.unlock()
        switch result {
        case .success(let response): continuation.resume(returning: response)
        case .failure(let error): continuation.resume(throwing: error)
        }
    }

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation?) async throws {
        let result = lock.withLock {
            observedConnectCalls.append((host, port))
            observedConnectCorrelations.append(correlation)
            return connectResult
        }
        try result.get()
    }

    func disconnect(correlation: DiagnosticCorrelation?) async {
        lock.withLock {
            observedDisconnectCount += 1
        }
    }

    func initialize(correlation: DiagnosticCorrelation?) async throws -> ELMInitializationReport {
        let result = lock.withLock {
            observedInitializeCorrelations.append(correlation)
            return initializeResult
        }
        return try result.get()
    }

    func send(_ command: String, correlation: DiagnosticCorrelation?) async throws -> String {
        let (shouldSuspend, result) = lock.withLock {
            observedCommands.append(command)
            observedCommandCorrelations.append(correlation)
            let shouldSuspend = command == suspendedSendCommand
            if shouldSuspend { suspendedSendCommand = nil }
            let result = responses[command] ?? .failure(ELMError.emptyResponse)
            let newFrames = queuedUnsolicitedResponses.removeValue(forKey: command) ?? []
            availableUnsolicitedFrames.append(contentsOf: newFrames)
            return (shouldSuspend, result)
        }

        if shouldSuspend {
            return try await withCheckedThrowingContinuation { continuation in
                lock.withLock {
                    pendingSend = continuation
                    suspendedSendActive = true
                }
            }
        }
        return try result.get()
    }

    func takeUnsolicitedFrames(after command: String, correlation: DiagnosticCorrelation?) async -> [String] {
        lock.withLock {
            let frames = availableUnsolicitedFrames
            availableUnsolicitedFrames.removeAll()
            return frames
        }
    }
}
