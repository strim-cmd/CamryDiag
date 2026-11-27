import Foundation
import Combine

struct DiagnosticConnectionState: Equatable, Sendable {
    let isConnected: Bool
    let status: String
}

protocol DiagnosticSession: Sendable {
    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> { get }

    func connect(host: String, port: UInt16) async throws
    func disconnect() async
    func initialize() async throws -> ELMInitializationReport
    func send(_ command: String) async throws -> String
    func takeUnsolicitedFrames(after command: String) async -> [String]
}

extension DiagnosticSession {
    func takeUnsolicitedFrames(after command: String) async -> [String] {
        []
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

    func connect(host: String, port: UInt16) async throws {
        try await client.connect(host: host, port: port)
    }

    func disconnect() async {
        await client.disconnect()
    }

    func initialize() async throws -> ELMInitializationReport {
        await client.initialize()
    }

    func send(_ command: String) async throws -> String {
        try await client.send(command)
    }

    func takeUnsolicitedFrames(after command: String) async -> [String] {
        client.takeUnsolicitedFrames()
    }
}
