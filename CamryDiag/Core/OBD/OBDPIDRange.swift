import Foundation

enum OBDPIDRange: String, CaseIterable, Sendable {
    case range00 = "00"
    case range20 = "20"
    case range40 = "40"
    case range60 = "60"
    case range80 = "80"
    case rangeA0 = "A0"
    case rangeC0 = "C0"
    case rangeE0 = "E0"

    var responsePID: UInt8 {
        UInt8(rawValue, radix: 16) ?? 0
    }

    var command: OBDCommand {
        switch self {
        case .range00: return .supportedPIDs
        case .range20: return .supportedPIDs21To40
        case .range40: return .supportedPIDs41To60
        case .range60: return .supportedPIDs61To80
        case .range80: return .supportedPIDs81ToA0
        case .rangeA0: return .supportedPIDsA1ToC0
        case .rangeC0: return .supportedPIDsC1ToE0
        case .rangeE0: return .supportedPIDsE1ToFF
        }
    }

    var commandString: String { command.rawValue }

    var firstPID: UInt8 {
        responsePID == 0x00 ? 0x01 : responsePID + 1
    }

    var lastPID: UInt8 {
        switch self {
        case .range00: return 0x20
        case .rangeE0: return 0xFF
        default: return responsePID + 0x20
        }
    }

    var next: OBDPIDRange? {
        switch self {
        case .range00: return .range20
        case .range20: return .range40
        case .range40: return .range60
        case .range60: return .range80
        case .range80: return .rangeA0
        case .rangeA0: return .rangeC0
        case .rangeC0: return .rangeE0
        case .rangeE0: return nil
        }
    }

    func contains(_ pid: UInt8) -> Bool {
        pid >= firstPID && pid <= lastPID
    }
}
