import Foundation

enum PIDSupportState: Equatable, Sendable {
    case notDiscovered
    case discovering
    case completed
    case partiallyDiscovered(PIDSupportFailure)
    case failed(PIDSupportFailure)

    var logIdentifier: String {
        switch self {
        case .notDiscovered: return "notDiscovered"
        case .discovering: return "discovering"
        case .completed: return "completed"
        case .partiallyDiscovered: return "partiallyDiscovered"
        case .failed: return "failed"
        }
    }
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
        case .noData(let raw):
            return raw.map { "Нет ответа ECU: \(DiagnosticLogSanitizer.rawPayload($0))" } ?? "Нет ответа ECU."
        case .negativeResponse(let raw):
            return raw.map { "Отрицательный ответ ECU: \(DiagnosticLogSanitizer.rawPayload($0))" } ?? "Отрицательный ответ ECU."
        case .malformedResponse(let message): return DiagnosticLogSanitizer.text(message)
        case .wrongMode(let actual): return "Ожидался ответ 41, получен \(String(format: "%02X", actual))."
        case .wrongPID(let expected, let actual):
            return "Ожидался PID \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .reservedContinuationSet: return "Last-range continuation bit is set."
        case .adapter(let message): return "Ошибка адаптера: \(DiagnosticLogSanitizer.text(message))"
        case .connection(let message): return "Ошибка соединения: \(DiagnosticLogSanitizer.text(message))"
        case .timeout(let message): return DiagnosticLogSanitizer.text(message)
        case .cancellation: return "Операция отменена."
        case .unknown(let message): return DiagnosticLogSanitizer.text(message)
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

    func supportStatus(for pid: UInt8) -> PIDSupportStatus {
        let isProcessed = processedRanges.contains { range in
            pid >= range.firstPID && pid <= range.lastPID
        }
        if isProcessed {
            return supportedPIDs.contains(pid) ? .supported : .unsupported
        }

        let isUnconfirmed = unconfirmedRanges.contains { command in
            guard let range = OBDPIDRange.allCases.first(where: { $0.commandString == command }) else {
                return false
            }
            return range.contains(pid)
        }
        if isUnconfirmed { return .unknown }

        switch state {
        case .notDiscovered, .discovering:
            return .notDiscovered
        case .partiallyDiscovered(let failure), .failed(let failure):
            return .discoveryIncomplete(failure)
        case .completed:
            return .unknown
        }
    }

    func availability(for pid: UInt8) -> PIDAvailability {
        supportStatus(for: pid).availability
    }
}
