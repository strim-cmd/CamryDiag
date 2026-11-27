import Foundation

enum PIDSupportState: Equatable, Sendable {
    case notDiscovered
    case discovering
    case completed
    case partiallyDiscovered(PIDSupportFailure)
    case failed(PIDSupportFailure)
}

enum PIDSupportFailure: Equatable, Sendable, LocalizedError {
    case noData(String?)
    case negativeResponse(String?)
    case malformedResponse(String)
    case wrongMode(actual: UInt8)
    case wrongPID(expected: UInt8, actual: UInt8)
    case reservedContinuationSet
    case adapter(String)
    case connection(String)
    case timeout(String)
    case cancellation
    case unknown(String)

    var description: String {
        switch self {
        case .noData(let raw): return raw.map { "Нет ответа ECU: \($0)" } ?? "Нет ответа ECU."
        case .negativeResponse(let raw): return raw.map { "Отрицательный ответ ECU: \($0)" } ?? "Отрицательный ответ ECU."
        case .malformedResponse(let message): return message
        case .wrongMode(let actual): return "Ожидался ответ 41, получен \(String(format: "%02X", actual))."
        case .wrongPID(let expected, let actual):
            return "Ожидался PID \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .reservedContinuationSet: return "Last-range continuation bit is set."
        case .adapter(let message): return "Ошибка адаптера: \(message)"
        case .connection(let message): return "Ошибка соединения: \(message)"
        case .timeout(let message): return message
        case .cancellation: return "Операция отменена."
        case .unknown(let message): return message
        }
    }

    var errorDescription: String? { description }
}

enum PIDRangeStatus: Equatable, Sendable {
    case completed(hasNextRange: Bool)
    case noData
    case failed(PIDSupportFailure)
}

struct PIDRangeDiscovery: Equatable, Sendable {
    let command: String
    let firstPID: UInt8
    let lastPID: UInt8
    let status: PIDRangeStatus
    let rawResponse: String?
}

enum PIDAvailability: Equatable, Sendable {
    case supported
    case unsupported
    case unknown
}

struct PIDSupportReport: Equatable, Sendable {
    let state: PIDSupportState
    let supportedPIDs: [UInt8]
    let processedRanges: [PIDRangeDiscovery]
    let unconfirmedRanges: [String]
    let failure: PIDSupportFailure?
    let discoveredAt: Date?

    static let notDiscovered = PIDSupportReport(
        state: .notDiscovered,
        supportedPIDs: [],
        processedRanges: [],
        unconfirmedRanges: [],
        failure: nil,
        discoveredAt: nil
    )

    func availability(for pid: UInt8) -> PIDAvailability {
        guard let range = processedRanges.first(where: { $0.firstPID <= pid && pid <= $0.lastPID }) else {
            return .unknown
        }
        switch range.status {
        case .completed:
            return supportedPIDs.contains(pid) ? .supported : .unsupported
        case .noData, .failed:
            return .unknown
        }
    }
}
