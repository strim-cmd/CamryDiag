import XCTest
@testable import CamryDiag

final class DiagnosticLogExportTests: XCTestCase {
    private let firstDate = Date(timeIntervalSince1970: 1_700_000_000.25)
    private let secondDate = Date(timeIntervalSince1970: 1_700_000_060.75)
    private let exportedAt = Date(timeIntervalSince1970: 1_700_000_120.5)

    private func makeEvent(name: String, timestamp: Date, category: DiagnosticLogCategory = .obd) -> DiagnosticLogEvent {
        DiagnosticLogEvent(
            timestamp: timestamp,
            category: category,
            severity: .info,
            name: name,
            message: "Экспортируемое событие",
            rawResponse: "410C1AF8"
        )
    }

    private func exporter() -> DiagnosticLogExporter {
        DiagnosticLogExporter(appVersion: "1.2.3", buildNumber: "42")
    }

    func testExportIncludesAppAndBuildInformation() {
        let export = exporter().makeExport(events: [], now: exportedAt)
        XCTAssertEqual(export.appVersion, "1.2.3")
        XCTAssertEqual(export.buildNumber, "42")
        XCTAssertEqual(export.exportedAt, exportedAt)
    }

    func testExportCountsEventsAndCoversTimeRange() {
        let events = [
            makeEvent(name: "first", timestamp: firstDate),
            makeEvent(name: "second", timestamp: secondDate)
        ]
        let export = exporter().makeExport(events: events, now: exportedAt)
        XCTAssertEqual(export.eventCount, 2)
        XCTAssertEqual(export.coveredFrom, firstDate)
        XCTAssertEqual(export.coveredTo, secondDate)
    }

    func testExportContainsRedactionNotice() {
        let export = exporter().makeExport(events: [], now: exportedAt)
        XCTAssertFalse(export.redactionNotice.isEmpty)
        XCTAssertTrue(export.redactionNotice.contains("rawResponse"))
    }

    func testExportPreservesEventOrder() {
        let events = [
            makeEvent(name: "first", timestamp: firstDate),
            makeEvent(name: "second", timestamp: secondDate)
        ]
        let export = exporter().makeExport(events: events, now: exportedAt)
        XCTAssertEqual(export.events.map(\.name), ["first", "second"])
    }

    func testExportDataDecodesAsJSON() throws {
        let event = DiagnosticLogEvent(
            timestamp: firstDate,
            category: .obd,
            severity: .info,
            name: "fixture",
            message: "Bearer export-secret endpoint 127.0.0.1:35000",
            metadata: ["password": "export-metadata-secret"],
            rawRequest: "010C token=export-request-secret",
            rawResponse: "410C1AF8 password: export-response-secret"
        )
        let export = exporter().makeExport(events: [event], now: exportedAt)
        let data = try exporter().data(for: export)
        let serialized = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(serialized.contains("export-secret"))
        XCTAssertFalse(serialized.contains("export-metadata-secret"))
        XCTAssertFalse(serialized.contains("export-request-secret"))
        XCTAssertFalse(serialized.contains("export-response-secret"))
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))
        XCTAssertTrue(serialized.contains("410C1AF8"))
        let decoded = try DiagnosticLogCoding.decoder.decode(DiagnosticLogExport.self, from: data)
        XCTAssertEqual(decoded, export)
    }

    func testExportSanitizesDecodedLegacyEvent() throws {
        let line = #"{"id":"legacy-event-id","timestamp":"2023-11-14T22:13:20.500Z","schemaVersion":1,"category":"elm327","severity":"warning","name":"legacy-event","sessionIdentifier":"Bearer legacy-session-secret","operationIdentifier":"token=legacy-operation-secret","commandIdentifier":"010C","message":"password: legacy-message-secret endpoint 127.0.0.1:35000","metadata":{"authorization":"Bearer legacy-metadata-secret","note":"ssid LegacyWiFi"},"rawRequest":"010C api_key: legacy-request-secret","rawResponse":"410C1AF8 token=legacy-response-secret [2001:db8::1]:35000","errorClass":"protocolError"}"#

        let decoded = try DiagnosticLogCoding.decode(line: line)
        let export = exporter().makeExport(events: [decoded], now: exportedAt)
        let data = try exporter().data(for: export)
        let serialized = String(decoding: data, as: UTF8.self)

        XCTAssertFalse(serialized.contains("legacy-session-secret"))
        XCTAssertFalse(serialized.contains("legacy-operation-secret"))
        XCTAssertFalse(serialized.contains("legacy-message-secret"))
        XCTAssertFalse(serialized.contains("legacy-metadata-secret"))
        XCTAssertFalse(serialized.contains("LegacyWiFi"))
        XCTAssertFalse(serialized.contains("legacy-request-secret"))
        XCTAssertFalse(serialized.contains("legacy-response-secret"))
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))
        XCTAssertFalse(serialized.contains("2001:db8::1"))
        XCTAssertTrue(serialized.contains("legacy-event"))
        XCTAssertTrue(serialized.contains("010C"))
        XCTAssertTrue(serialized.contains("410C1AF8"))
    }

    func testExportBytesSanitizeHardenedPatterns() throws {
        let event = DiagnosticLogEvent(
            timestamp: firstDate,
            category: .elm327,
            severity: .warning,
            name: "hardened-export",
            message: "ПАРОЛЬ=\"hunter2\" https://user:pass@мойроутер.local:35000 fe80::1%en0 Bearer abc%20def",
            metadata: ["api_key": "key456", "note": "ssid HomeWiFi"],
            rawRequest: "\"secret\": \"escaped\" 010C",
            rawResponse: "410C1AF8 2001:0db8::1"
        )
        let data = try exporter().data(for: exporter().makeExport(events: [event], now: exportedAt))
        let serialized = String(decoding: data, as: UTF8.self)

        XCTAssertFalse(serialized.contains("hunter2"))
        XCTAssertFalse(serialized.contains("user:pass"))
        XCTAssertFalse(serialized.contains("мойроутер"))
        XCTAssertFalse(serialized.contains("35000"))
        XCTAssertFalse(serialized.contains("fe80::1%en0"))
        XCTAssertFalse(serialized.contains("abc%20def"))
        XCTAssertFalse(serialized.contains("key456"))
        XCTAssertFalse(serialized.contains("HomeWiFi"))
        XCTAssertFalse(serialized.contains("escaped"))
        XCTAssertFalse(serialized.contains("2001:0db8::1"))
        XCTAssertTrue(serialized.contains("410C1AF8"))
        XCTAssertTrue(serialized.contains("010C"))
    }

    func testFilterExcludesOtherCategories() {
        let events = [
            makeEvent(name: "obd", timestamp: firstDate, category: .obd),
            makeEvent(name: "ui", timestamp: secondDate, category: .ui)
        ]
        let filtered = DiagnosticLogFilter(categories: [.obd]).applying(to: events)
        XCTAssertEqual(filtered.map(\.name), ["obd"])
    }

    func testEmptyExportHasNoCoverage() {
        let export = exporter().makeExport(events: [], now: exportedAt)
        XCTAssertEqual(export.eventCount, 0)
        XCTAssertNil(export.coveredFrom)
        XCTAssertNil(export.coveredTo)
    }
}
