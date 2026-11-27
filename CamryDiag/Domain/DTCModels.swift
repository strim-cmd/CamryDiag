import Foundation

enum DTCCategory: String, CaseIterable, Sendable {
    case stored
    case pending
    case permanent

    var service: DTCService {
        switch self {
        case .stored: return .stored
        case .pending: return .pending
        case .permanent: return .permanent
        }
    }

    var displayName: String {
        switch self {
        case .stored: return "Сохранённые (03)"
        case .pending: return "Предварительные (07)"
        case .permanent: return "Постоянные (0A)"
        }
    }
}

enum DTCService: String, CaseIterable, Sendable {
    case stored = "03"
    case pending = "07"
    case permanent = "0A"

    var category: DTCCategory {
        switch self {
        case .stored: return .stored
        case .pending: return .pending
        case .permanent: return .permanent
        }
    }

    var requestByte: UInt8 {
        switch self {
        case .stored: return 0x03
        case .pending: return 0x07
        case .permanent: return 0x0A
        }
    }

    var positiveResponse: UInt8 {
        switch self {
        case .stored: return 0x43
        case .pending: return 0x47
        case .permanent: return 0x4A
        }
    }
}

enum DTCSource: Equatable, Sendable {
    case unknown(headersDisabled: Bool)
    case reported(String)

    var displayText: String {
        switch self {
        case .unknown(let headersDisabled):
            return headersDisabled ? "неизвестен (ATH0)" : "неизвестен"
        case .reported(let value):
            return value
        }
    }
}

struct DTCValue: Equatable, Sendable {
    let high: UInt8
    let low: UInt8

    var raw: UInt16 {
        (UInt16(high) << 8) | UInt16(low)
    }

    var hex: String {
        String(format: "%04X", raw)
    }
}
