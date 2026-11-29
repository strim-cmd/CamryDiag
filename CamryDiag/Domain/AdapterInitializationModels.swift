import Foundation

enum AdapterInitializationFailure: Equatable, Sendable, LocalizedError {
    case adapterTimeout(String)
    case commandTimeout(String)
    case connectionFailure(String)
    case notConnected(String)
    case adapterRejected(String)
    case unableToConnect(String)
    case canError(String)
    case busInitError(String)
    case noData
    case malformedResponse(String)
    case negativeResponse(String)
    case emptyResponse
    case multipleResponses(String)
    case cancellation
    case unknown(String)

    var description: String {
        switch self {
        case .adapterTimeout(let message): return message
        case .commandTimeout(let message): return message
        case .connectionFailure(let message): return message
        case .notConnected(let message): return message
        case .adapterRejected(let message): return message.isEmpty ? "?" : message
        case .unableToConnect(let message): return message
        case .canError(let message): return message
        case .busInitError(let message): return message
        case .noData: return "NO DATA"
        case .malformedResponse(let message): return message
        case .negativeResponse(let message): return message
        case .emptyResponse: return "пустой ответ"
        case .multipleResponses(let message): return message
        case .cancellation: return "операция отменена"
        case .unknown(let message): return message
        }
    }

    var errorDescription: String? { description }
}

enum AdapterInitializationState: Equatable, Sendable {
    case notInitialized
    case initializing
    case initialized
    case partiallyInitialized(AdapterInitializationFailure)
    case adapterError(AdapterInitializationFailure)
    case ecuCommunicationUnavailable(AdapterInitializationFailure)
    case failed(AdapterInitializationFailure)

    var logIdentifier: String {
        switch self {
        case .notInitialized: return "notInitialized"
        case .initializing: return "initializing"
        case .initialized: return "initialized"
        case .partiallyInitialized: return "partiallyInitialized"
        case .adapterError: return "adapterError"
        case .ecuCommunicationUnavailable: return "ecuCommunicationUnavailable"
        case .failed: return "failed"
        }
    }
}

enum ECUCommunicationState: Equatable, Sendable {
    case notChecked
    case responded
    case noData
    case negativeResponse
    case malformed
    case failed(AdapterInitializationFailure)
}

struct AdapterTranscriptEntry: Equatable, Sendable {
    let command: String
    let rawResponses: [String]
}

enum AdapterInitializationCommandOutcome: Equatable, Sendable {
    case succeeded
    case failed(AdapterInitializationFailure)
}

struct AdapterInitializationCommandResult: Equatable, Sendable, Identifiable {
    let sequence: Int
    let command: String
    let rawResponses: [String]
    let outcome: AdapterInitializationCommandOutcome

    var id: String { "\(sequence)-\(command)" }
}

struct AdapterInitializationReport: Equatable, Sendable {
    let state: AdapterInitializationState
    let adapterIdentification: String?
    let protocolBefore: String?
    let protocolAfter: String?
    let ecuCommunication: ECUCommunicationState
    let ecuRawResponse: String?
    let failure: AdapterInitializationFailure?
    let commands: [AdapterInitializationCommandResult]
    let transcript: [AdapterTranscriptEntry]
    let startedAt: Date
    let finishedAt: Date

    init(
        state: AdapterInitializationState,
        adapterIdentification: String?,
        protocolBefore: String?,
        protocolAfter: String?,
        ecuCommunication: ECUCommunicationState,
        ecuRawResponse: String? = nil,
        failure: AdapterInitializationFailure?,
        commands: [AdapterInitializationCommandResult],
        transcript: [AdapterTranscriptEntry],
        startedAt: Date,
        finishedAt: Date
    ) {
        self.state = state
        self.adapterIdentification = adapterIdentification
        self.protocolBefore = protocolBefore
        self.protocolAfter = protocolAfter
        self.ecuCommunication = ecuCommunication
        self.ecuRawResponse = ecuRawResponse
        self.failure = failure
        self.commands = commands
        self.transcript = transcript
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }
}
