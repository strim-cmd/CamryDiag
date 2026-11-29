import Foundation
import Combine

struct DiagnosticConnectionState: Equatable, Sendable {
    let isConnected: Bool
    let status: String
}

protocol DiagnosticSession: Sendable {
    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> { get }

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation?) async throws
    func disconnect(correlation: DiagnosticCorrelation?) async
    func initialize(correlation: DiagnosticCorrelation?) async throws -> ELMInitializationReport
    func send(_ command: String, correlation: DiagnosticCorrelation?) async throws -> String
    func takeUnsolicitedFrames(after command: String, correlation: DiagnosticCorrelation?) async -> [String]
}

extension DiagnosticSession {
    func connect(host: String, port: UInt16) async throws {
        try await connect(host: host, port: port, correlation: nil)
    }

    func disconnect() async {
        await disconnect(correlation: nil)
    }

    func initialize() async throws -> ELMInitializationReport {
        try await initialize(correlation: nil)
    }

    func send(_ command: String) async throws -> String {
        try await send(command, correlation: nil)
    }

    func takeUnsolicitedFrames(after command: String) async -> [String] {
        await takeUnsolicitedFrames(after: command, correlation: nil)
    }
}

final class ELMDiagnosticSession: DiagnosticSession, @unchecked Sendable {
    private let client: ELM327Client

    init(client: ELM327Client) {
        self.client = client
    }

    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        client.connectionStatePublisher
            .map { DiagnosticConnectionState(isConnected: $0.0, status: $0.1) }
            .eraseToAnyPublisher()
    }

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation?) async throws {
        try await client.connect(host: host, port: port, correlation: correlation)
    }

    func disconnect(correlation: DiagnosticCorrelation?) async {
        await client.disconnect(correlation: correlation)
    }

    func initialize(correlation: DiagnosticCorrelation?) async throws -> ELMInitializationReport {
        await client.initialize(correlation: correlation)
    }

    func send(_ command: String, correlation: DiagnosticCorrelation?) async throws -> String {
        try await client.send(command, correlation: correlation)
    }

    func takeUnsolicitedFrames(after command: String, correlation: DiagnosticCorrelation?) async -> [String] {
        client.takeUnsolicitedFrames()
    }
}
