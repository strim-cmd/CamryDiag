import Foundation

enum PIDSupportStatus: Equatable, Sendable {
    case supported
    case unsupported
    case unknown
    case notDiscovered
    case discoveryIncomplete(PIDSupportFailure)

    var availability: PIDAvailability {
        switch self {
        case .supported: return .supported
        case .unsupported: return .unsupported
        case .unknown: return .unknown
        case .notDiscovered: return .notDiscovered
        case .discoveryIncomplete(let failure): return .discoveryIncomplete(failure)
        }
    }
}

enum PIDReadState: Equatable, Sendable {
    case notRequested
    case value(OBDDecodedValue)
    case unavailable(String)
    case readError(String)
}

enum PIDAvailability: Equatable, Sendable {
    case supported
    case unsupported
    case unknown
    case notDiscovered
    case discoveryIncomplete(PIDSupportFailure)
    case unavailable(String)
    case readError(String)
}

struct PIDParameterReading: Equatable, Sendable {
    let id: OBDParameterID
    let metadata: OBDPIDMetadata
    let support: PIDSupportStatus
    let read: PIDReadState

    var availability: PIDAvailability {
        switch read {
        case .notRequested:
            return support.availability
        case .value:
            return .supported
        case .unavailable(let reason):
            return .unavailable(reason)
        case .readError(let reason):
            return .readError(reason)
        }
    }

    var numericValue: Double? {
        if case .value(let decoded) = read { return decoded.value }
        return nil
    }
}
