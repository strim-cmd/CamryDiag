import Foundation
import SwiftUI

enum DiagnosticReportFormatter {
    static func statusText(_ status: DiagnosticReportStatus) -> String {
        status.label
    }

    static func statusColor(_ status: DiagnosticReportStatus) -> Color {
        switch status {
        case .success, .noErrors: return .green
        case .readFailed: return .red
        case .unavailable, .unknown: return .orange
        case .notAttempted: return .secondary
        case .inProgress: return .blue
        }
    }

    static func severityText(_ severity: DiagnosticReportIssueSeverity) -> String {
        switch severity {
        case .error: return "Ошибка"
        case .warning: return "Предупреждение"
        }
    }

    static func severityColor(_ severity: DiagnosticReportIssueSeverity) -> Color {
        switch severity {
        case .error: return .red
        case .warning: return .orange
        }
    }

    static func stageText(_ stage: DiagnosticReportStage) -> String {
        stage.displayName
    }

    static func ecuCommunicationText(_ state: ECUCommunicationState) -> String {
        switch state {
        case .notChecked: return "не проверялось"
        case .responded: return "ECU ответил"
        case .noData: return "NO DATA"
        case .negativeResponse: return "отрицательный ответ ECU"
        case .malformed: return "некорректный ответ ECU"
        case .failed(let failure): return "ошибка: \(failure.description)"
        }
    }

    static func freezeFrameSupportText(_ support: FreezeFrameSupportStatus) -> String {
        switch support {
        case .supported: return "подтверждена"
        case .unsupported: return "не подтверждена"
        case .unknown: return "неизвестно"
        case .unconfirmed: return "не подтверждена"
        }
    }

    static func freezeFrameStatusText(_ state: FreezeFrameReadState) -> String {
        switch state {
        case .notRead: return "Freeze frame ещё не считывался."
        case .reading: return "Чтение freeze frame…"
        case .noFrame(let frame): return "Кадр \(frame) не содержит сохранённых данных."
        case .success(let snapshot):
            let dtc = snapshot.dtc?.code ?? "—"
            return "Кадр \(snapshot.frame), DTC \(dtc)."
        case .unavailable(let reason): return "Нет данных freeze frame: \(reason)."
        case .failed(let failure): return "Ошибка чтения freeze frame: \(failure.localizedDescription)"
        }
    }

    static func freezeFrameValueText(for parameter: FreezeFrameParameter) -> String {
        guard let value = parameter.numericValue else {
            switch parameter.read {
            case .notRead, .success: return "—"
            case .unavailable: return "Н/Д"
            case .failed: return "Ошибка"
            }
        }
        let unit = parameter.unit.map { " \($0)" } ?? ""
        return "\(String(format: "%g", value))\(unit)"
    }

    static func freezeFrameAvailabilityText(for parameter: FreezeFrameParameter) -> String {
        availabilityText(parameter.availability)
    }

    static func availabilityText(_ availability: PIDAvailability) -> String {
        switch availability {
        case .supported: return "подтверждён"
        case .unsupported: return "не поддерживается"
        case .unknown: return "неизвестно"
        case .notDiscovered: return "discovery не выполнялся"
        case .discoveryIncomplete(let failure): return "discovery частичный: \(failure.description)"
        case .unavailable(let reason): return reason
        case .readError(let reason): return reason
        }
    }

    static func availabilityText(_ availability: FreezeFrameAvailability) -> String {
        switch availability {
        case .supported: return "подтверждён"
        case .unsupported: return "не поддерживается"
        case .unknown: return "неизвестно"
        case .notRead: return "не читалось"
        case .unavailable(let reason): return reason
        case .failed(let reason): return reason
        }
    }

    static func dtcStatusText(_ state: DTCReadState) -> String {
        switch state {
        case .notRead: return "Коды ещё не считаны."
        case .reading: return "Чтение…"
        case .success(let codes):
            return codes.isEmpty ? "Коды не возвращены." : "Кодов: \(codes.count)"
        case .empty: return "Кодов не обнаружено."
        case .unavailable(let reason): return "Нет данных от ECU: \(reason)."
        case .failed(let failure): return "Ошибка чтения: \(failure.localizedDescription)"
        }
    }

    static func dtcSourceText(for code: DiagnosticCode) -> String {
        "Источник: \(code.source.displayText); режим: \(code.service.rawValue); код: \(code.code)"
    }

    static func pidRangeStatusText(_ status: PIDRangeStatus) -> String {
        switch status {
        case .completed(let hasNextRange): return hasNextRange ? "завершён, есть продолжение" : "завершён"
        case .noData: return "NO DATA"
        case .failed(let failure): return "ошибка: \(failure.description)"
        }
    }

    static func pidListText(_ values: [UInt8]) -> String {
        guard !values.isEmpty else { return "—" }
        return values.map { String(format: "%02X", $0) }.joined(separator: ", ")
    }

    static func listText(_ values: [String]) -> String {
        values.isEmpty ? "—" : values.joined(separator: ", ")
    }

    static func dateText(_ date: Date?) -> String {
        date?.formatted() ?? "—"
    }

    static func valueText(_ value: Double?, unit: String?) -> String {
        guard let value else { return "—" }
        let unitText = unit.map { " \($0)" } ?? ""
        return "\(String(format: "%g", value))\(unitText)"
    }

    static func liveValueText(for reading: PIDParameterReading) -> String {
        switch reading.read {
        case .notRequested: return "—"
        case .value(let decoded): return String(format: "%g", decoded.value)
        case .unavailable: return "Н/Д"
        case .readError: return "Ошибка"
        }
    }

    static func liveUnitText(for reading: PIDParameterReading) -> String {
        guard case .value(let decoded) = reading.read else { return "" }
        return decoded.unit ?? reading.metadata.standard.unit ?? ""
    }

    static func codeText(_ codes: [DiagnosticCode]) -> String {
        codes.isEmpty ? "—" : codes.map(\.code).joined(separator: ", ")
    }
}
