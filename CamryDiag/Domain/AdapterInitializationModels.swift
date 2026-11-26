import Foundation

enum AdapterInitializationFailure: Equatable, Sendable, LocalizedError {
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

struct AdapterInitializationReport: Equatable, Sendable {
    let state: AdapterInitializationState
    let adapterIdentification: String?
    let protocolBefore: String?
    let protocolAfter: String?
    let ecuCommunication: ECUCommunicationState
    let failure: AdapterInitializationFailure?
    let transcript: [AdapterTranscriptEntry]
    let startedAt: Date
    let finishedAt: Date
}
