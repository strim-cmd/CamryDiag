import Foundation

enum FreezeFrameSupportStatus: Equatable, Sendable {
    case supported
    case unsupported
    case unknown
    case unconfirmed
}

enum FreezeFrameParameterReadState: Equatable, Sendable {
    case notRead
    case success(FreezeFrameValue)
    case unavailable(String)
    case failed(String)
}

enum FreezeFrameAvailability: Equatable, Sendable {
    case supported
    case unsupported
    case unknown
    case notRead
    case unavailable(String)
    case failed(String)
}

struct FreezeFrameValue: Equatable, Sendable {
    let decoded: OBDDecodedValue
    let frame: UInt8
    let pid: UInt8

    var value: Double { decoded.value }
    var unit: String? { decoded.unit }
    var rawResponse: String { decoded.rawResponse }
    var rawBytes: [UInt8] { decoded.rawBytes }
    var decoderID: String { decoded.decoderID }
    var decodedAt: Date { decoded.decodedAt }
}

struct FreezeFrameParameter: Equatable, Sendable {
    let id: OBDParameterID
    let pid: UInt8
    let metadata: OBDPIDMetadata
    let support: FreezeFrameSupportStatus
    let read: FreezeFrameParameterReadState

    var displayName: String { metadata.presentation.displayName }
    var unit: String? { metadata.standard.unit }

    var numericValue: Double? {
        if case .success(let value) = read { return value.value }
        return nil
    }

    var frame: UInt8? {
        if case .success(let value) = read { return value.frame }
        return nil
    }

    var availability: FreezeFrameAvailability {
        switch read {
        case .notRead:
            switch support {
            case .supported: return .supported
            case .unsupported: return .unsupported
            case .unknown, .unconfirmed: return .unknown
            }
        case .success:
            return .supported
        case .unavailable(let reason):
            return .unavailable(reason)
        case .failed(let reason):
            return .failed(reason)
        }
    }
}

struct FreezeFrameSnapshot: Equatable, Sendable {
    let frame: UInt8
    let dtc: DiagnosticCode?
    let source: DTCSource
    let parameters: [OBDParameterID: FreezeFrameParameter]
    let supportedPIDs: Set<UInt8>
    let rawSupportResponse: String
    let receivedAt: Date
}

enum FreezeFrameReadState: Equatable, Sendable {
    case notRead
    case reading
    case noFrame(UInt8)
    case success(FreezeFrameSnapshot)
    case unavailable(String)
    case failed(DiagnosticFailure)
}

struct FreezeFrameResult: Equatable, Sendable {
    let state: FreezeFrameReadState
    let log: DiagnosticLog
    let readAt: Date
}
