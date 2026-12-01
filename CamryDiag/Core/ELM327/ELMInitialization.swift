import Foundation

enum ELMInitializationFailure: Equatable, Sendable, LocalizedError {
    case adapterTimeout(String)
    case commandTimeout(String)
    case connectionFailure(String)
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

    var isFatal: Bool {
        switch self {
        case .adapterTimeout, .commandTimeout, .connectionFailure, .adapterRejected,
             .unableToConnect, .canError, .busInitError, .cancellation:
            return true
        case .noData, .malformedResponse, .negativeResponse, .emptyResponse,
             .multipleResponses, .unknown:
            return false
        }
    }

    var description: String {
        switch self {
        case .adapterTimeout(let message): return message
        case .commandTimeout(let message): return message
        case .connectionFailure(let message): return message
        case .adapterRejected(let message): return message.isEmpty ? "?" : message
        case .unableToConnect(let message): return message
        case .canError(let message): return message
        case .busInitError(let message): return message
        case .noData: return "NO DATA"
        case .malformedResponse(let message): return message
        case .negativeResponse(let message): return message
        case .emptyResponse: return "empty response"
        case .multipleResponses(let message): return message
        case .cancellation: return "cancelled"
        case .unknown(let message): return message
        }
    }

    var errorDescription: String? { description }
}

enum ELMInitializationFailureMapper {
    static func failure(from error: Error) -> ELMInitializationFailure {
        guard let elmError = error as? ELMError else {
            return .unknown(String(describing: type(of: error)))
        }

        switch elmError {
        case .timeout(let message):
            return message.localizedCaseInsensitiveContains("подключ")
                ? .adapterTimeout(message)
                : .commandTimeout(message)
        case .connectionFailed(let message):
            return .connectionFailure(message)
        case .notConnected, .disconnected, .invalidAddress, .bufferOverflow:
            return .connectionFailure(elmError.logIdentifier)
        case .cancelled:
            return .cancellation
        case .noData:
            return .noData
        case .adapterError(let message):
            return failure(from: message)
        case .negativeResponse(let rawResponse):
            return .negativeResponse(rawResponse)
        case .unexpectedResponse(let message):
            return .malformedResponse(message)
        case .emptyResponse:
            return .emptyResponse
        case .multipleResponses:
            return .multipleResponses("multiple ECU responses")
        case .invalidCommand, .commandInProgress, .queueFull, .connectInProgress:
            return .adapterRejected(elmError.logIdentifier)
        }
    }

    static func failure(from message: String) -> ELMInitializationFailure {
        let normalized = message.uppercased()
        if normalized == "?" || normalized.hasPrefix("ERR") {
            return .adapterRejected(message)
        }
        if normalized.contains("UNABLE TO CONNECT") {
            return .unableToConnect(message)
        }
        if normalized.contains("CAN ERROR") {
            return .canError(message)
        }
        if normalized.contains("BUS INIT") && normalized.contains("ERROR") {
            return .busInitError(message)
        }
        if normalized.contains("NO DATA") {
            return .noData
        }
        return .adapterRejected(message)
    }
}

enum ELMInitializationStepResult: Equatable, Sendable {
    case succeeded
    case failed(ELMInitializationFailure)
}

struct ELMInitializationStep: Equatable, Sendable {
    let command: String
    let rawResponses: [String]
    let result: ELMInitializationStepResult
}

struct ELMTranscriptEntry: Equatable, Sendable {
    let command: String
    let rawResponses: [String]
}

struct ELMRawFrame: Equatable, Sendable {
    let sequence: UInt64
    let text: String
    let receivedAt: Date
}

enum ELMECUCommunicationResult: Equatable, Sendable {
    case notChecked
    case responded(rawResponse: String)
    case noData(rawResponse: String?)
    case negativeResponse(rawResponse: String?)
    case malformed(rawResponse: String?)
    case failed(ELMInitializationFailure, rawResponse: String?)
}

enum ELMInitializationOutcome: Equatable, Sendable {
    case initialized
    case partiallyInitialized(ELMInitializationFailure)
    case adapterError(ELMInitializationFailure)
    case ecuCommunicationUnavailable(ELMInitializationFailure)

    var logIdentifier: String {
        switch self {
        case .initialized: return "initialized"
        case .partiallyInitialized: return "partiallyInitialized"
        case .adapterError: return "adapterError"
        case .ecuCommunicationUnavailable: return "ecuCommunicationUnavailable"
        }
    }

    var failure: ELMInitializationFailure? {
        switch self {
        case .initialized:
            return nil
        case .partiallyInitialized(let failure), .adapterError(let failure),
             .ecuCommunicationUnavailable(let failure):
            return failure
        }
    }
}

struct ELMInitializationReport: Equatable, Sendable {
    let outcome: ELMInitializationOutcome
    let adapterIdentification: String?
    let protocolBefore: String?
    let protocolAfter: String?
    let ecuCommunication: ELMECUCommunicationResult
    let steps: [ELMInitializationStep]
    let rawObdResponse: String?
    let transcript: [ELMTranscriptEntry]
    let startedAt: Date
    let finishedAt: Date
}
