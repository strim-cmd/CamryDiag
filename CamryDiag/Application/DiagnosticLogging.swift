import Foundation

protocol DiagnosticLogReading: Sendable {
    func readEvents() async throws -> [DiagnosticLogEvent]
    func clear() async throws
}

struct DiagnosticLogFilter: Equatable, Sendable {
    var categories: Set<DiagnosticLogCategory>?
    var severities: Set<DiagnosticLogSeverity>?
    var searchText: String?

    func applying(to events: [DiagnosticLogEvent]) -> [DiagnosticLogEvent] {
        let needle = searchText?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return events.filter { event in
            if let categories, !categories.contains(event.category) { return false }
            if let severities, !severities.contains(event.severity) { return false }
            guard let needle, !needle.isEmpty else { return true }
            let haystack = [
                event.name,
                event.message,
                event.commandIdentifier ?? "",
                event.rawRequest ?? "",
                event.rawResponse ?? "",
                event.metadata.values.joined(separator: " ")
            ].joined(separator: " ").lowercased()
            return haystack.contains(needle)
        }
    }
}

struct DiagnosticLogExport: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let exportedAt: Date
    let appVersion: String?
    let buildNumber: String?
    let eventCount: Int
    let coveredFrom: Date?
    let coveredTo: Date?
    let redactionNotice: String
    let events: [DiagnosticLogEvent]
}

protocol DiagnosticLogExporting: Sendable {
    func makeExport(events: [DiagnosticLogEvent], now: Date) -> DiagnosticLogExport
    func data(for export: DiagnosticLogExport) throws -> Data
}

struct DiagnosticLogExporter: DiagnosticLogExporting {
    let appVersion: String?
    let buildNumber: String?

    func makeExport(events: [DiagnosticLogEvent], now: Date = Date()) -> DiagnosticLogExport {
        DiagnosticLogExport(
            schemaVersion: DiagnosticLogSchema.currentVersion,
            exportedAt: now,
            appVersion: appVersion,
            buildNumber: buildNumber,
            eventCount: events.count,
            coveredFrom: events.first?.timestamp,
            coveredTo: events.last?.timestamp,
            redactionNotice: "Локальные диагностические события. Текстовые поля проходят эвристическую санитизацию, но она не гарантирует удаление всех секретов; проверьте экспорт перед отправкой. Сырые протокольные ответы помечены rawResponse.",
            events: events
        )
    }

    func data(for export: DiagnosticLogExport) throws -> Data {
        try DiagnosticLogCoding.encoder.encode(export)
    }
}
