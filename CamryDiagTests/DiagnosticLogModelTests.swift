import XCTest
@testable import CamryDiag

final class DiagnosticLogModelTests: XCTestCase {
    private func makeEvent(
        name: String = "testEvent",
        category: DiagnosticLogCategory = .application,
        severity: DiagnosticLogSeverity = .info,
        timestamp: Date = Date(timeIntervalSince1970: 1_700_000_000.5),
        metadata: [String: String] = [:]
    ) -> DiagnosticLogEvent {
        DiagnosticLogEvent(
            timestamp: timestamp,
            category: category,
            severity: severity,
            name: name,
            message: "Тестовое событие",
            metadata: metadata,
            rawRequest: "0100",
            rawResponse: "41 00 BE 3E B8 13",
            errorClass: .none
        )
    }

    func testEventUsesCurrentSchemaVersion() {
        XCTAssertEqual(makeEvent().schemaVersion, DiagnosticLogSchema.currentVersion)
        XCTAssertEqual(DiagnosticLogSchema.currentVersion, 1)
    }

    func testEventRoundTripsThroughJSONLine() throws {
        let event = makeEvent(metadata: ["source": "fixture"])
        let line = try DiagnosticLogCoding.encodeLine(event)
        let decoded = try DiagnosticLogCoding.decode(line: line)
        XCTAssertEqual(decoded, event)
    }

    func testTimestampIsEncodedAsISO8601WithFractionalSeconds() throws {
        let line = try DiagnosticLogCoding.encodeLine(makeEvent())
        XCTAssertTrue(line.contains("T"))
        XCTAssertTrue(line.contains(".500Z"))
    }

    func testMalformedLineIsRejected() {
        XCTAssertThrowsError(try DiagnosticLogCoding.decode(line: "not json"))
    }

    func testEventKeepsRawProtocolPayloads() throws {
        let event = makeEvent()
        let decoded = try DiagnosticLogCoding.decode(line: try DiagnosticLogCoding.encodeLine(event))
        XCTAssertEqual(decoded.rawRequest, "0100")
        XCTAssertEqual(decoded.rawResponse, "41 00 BE 3E B8 13")
    }

    func testFilterMatchesCategoryAndSeverity() {
        let first = makeEvent(name: "first", category: .elm327, severity: .error)
        let second = makeEvent(name: "second", category: .obd, severity: .info)
        let filter = DiagnosticLogFilter(
            categories: [.elm327],
            severities: [.error]
        )
        XCTAssertEqual(filter.applying(to: [first, second]), [first])
    }

    func testFilterMatchesSearchTextAcrossMetadata() {
        let event = makeEvent(metadata: ["command": "ATZ"])
        let filter = DiagnosticLogFilter(searchText: "atz")
        XCTAssertEqual(filter.applying(to: [event]), [event])
        XCTAssertTrue(DiagnosticLogFilter(searchText: "missing").applying(to: [event]).isEmpty)
    }

    func testEventIdentifiersAreDistinct() {
        XCTAssertNotEqual(makeEvent().id, makeEvent().id)
    }

    func testSanitizerRemovesNetworkEndpoints() {
        let text = DiagnosticLogSanitizer.text(
            "Ошибка 127.0.0.1:35000. adapter.invalid:35000. router.local:35000 " +
            "повтор 127.0.0.1:35000: таймаут " +
            "[2001:db8::1]:35000 fe80::1%en0 fc00::1 fd00::1 ::1 localhost " +
            "410C1AF8 ELM327 v1.5"
        )
        XCTAssertFalse(text.contains("127.0.0.1"))
        XCTAssertFalse(text.contains("adapter.invalid"))
        XCTAssertFalse(text.contains("router.local"))
        XCTAssertFalse(text.contains("2001:db8::1"))
        XCTAssertFalse(text.contains("fe80::1%en0"))
        XCTAssertFalse(text.contains("fc00::1"))
        XCTAssertFalse(text.contains("fd00::1"))
        XCTAssertFalse(text.contains("::1"))
        XCTAssertFalse(text.contains("localhost"))
        XCTAssertFalse(text.contains("35000"))
        XCTAssertTrue(text.contains("410C1AF8"))
        XCTAssertTrue(text.contains("ELM327 v1.5"))
    }

    func testSanitizerRedactsSecretsAndEndpointKeys() {
        let text = DiagnosticLogSanitizer.message(
            "password: hunter2 token=abc123 api_key: key456 " +
            "Authorization: Bearer bearer789 ssid HomeWiFi endpoint 192.0.2.10:35000"
        )
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertFalse(text.contains("abc123"))
        XCTAssertFalse(text.contains("key456"))
        XCTAssertFalse(text.contains("bearer789"))
        XCTAssertFalse(text.contains("HomeWiFi"))
        XCTAssertFalse(text.contains("192.0.2.10"))
        XCTAssertFalse(text.contains("35000"))
        XCTAssertTrue(text.contains("[redacted-secret]"))
        XCTAssertTrue(text.contains("[redacted-endpoint]"))

        let event = DiagnosticLogEvent(
            category: .connection,
            severity: .warning,
            name: "secret-field-fixture",
            sessionIdentifier: "password: session-secret",
            operationIdentifier: "Bearer operation-secret",
            commandIdentifier: "token=command-secret",
            message: "network: message-secret",
            metadata: ["password": "metadata-secret", "endpoint": "127.0.0.1:35000"],
            rawRequest: "010C token=request-secret",
            rawResponse: "410C1AF8 password: response-secret 127.0.0.1:35000"
        )
        let serialized = "\(event.sessionIdentifier ?? "") \(event.operationIdentifier ?? "") " +
            "\(event.commandIdentifier ?? "") \(event.message) " +
            "\(event.metadata.values.joined(separator: " ")) " +
            "\(event.rawRequest ?? "") \(event.rawResponse ?? "")"
        XCTAssertFalse(serialized.contains("session-secret"))
        XCTAssertFalse(serialized.contains("operation-secret"))
        XCTAssertFalse(serialized.contains("command-secret"))
        XCTAssertFalse(serialized.contains("message-secret"))
        XCTAssertFalse(serialized.contains("metadata-secret"))
        XCTAssertFalse(serialized.contains("request-secret"))
        XCTAssertFalse(serialized.contains("response-secret"))
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))
        XCTAssertTrue(event.rawResponse?.contains("410C1AF8") == true)
    }

    func testEventFieldsAreBounded() {
        let long = String(repeating: "x", count: 3000)
        let longRaw = String(repeating: "y", count: DiagnosticLogLimits.maxRawPayloadLength + 100)
        let event = DiagnosticLogEvent(
            category: .elm327,
            severity: .info,
            name: long,
            sessionIdentifier: long,
            operationIdentifier: long,
            commandIdentifier: long,
            message: long,
            metadata: ["key": long],
            rawRequest: longRaw,
            rawResponse: longRaw
        )

        XCTAssertEqual(event.name.count, DiagnosticLogLimits.maxIdentifierLength)
        XCTAssertEqual(event.sessionIdentifier?.count, DiagnosticLogLimits.maxIdentifierLength)
        XCTAssertEqual(event.operationIdentifier?.count, DiagnosticLogLimits.maxIdentifierLength)
        XCTAssertEqual(event.commandIdentifier?.count, DiagnosticLogLimits.maxIdentifierLength)
        XCTAssertEqual(event.message.count, DiagnosticLogLimits.maxMessageLength)
        XCTAssertEqual(event.metadata["key"]?.count, DiagnosticLogLimits.maxMetadataValueLength)
        XCTAssertEqual(event.rawRequest?.count, DiagnosticLogLimits.maxRawPayloadLength)
        XCTAssertEqual(event.rawResponse?.count, DiagnosticLogLimits.maxRawPayloadLength)
    }

    func testDiagnosticLogSanitizesUIFacingText() {
        let log = DiagnosticLog(
            text: "Bearer abc%20def password: hunter2 endpoint 127.0.0.1:35000 410C1AF8"
        )
        XCTAssertFalse(log.text.contains("abc%20def"))
        XCTAssertFalse(log.text.contains("hunter2"))
        XCTAssertFalse(log.text.contains("127.0.0.1"))
        XCTAssertFalse(log.text.contains("35000"))
        XCTAssertTrue(log.text.contains("410C1AF8"))
    }

    func testSanitizerHandlesCaseWhitespaceQuotesAndURLUserInfo() {
        let text = DiagnosticLogSanitizer.text(
            #"PASSWORD = "hunter2" TOKEN='abc123' https://user:pass@router.local:35000 keep"#
        )
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertFalse(text.contains("abc123"))
        XCTAssertFalse(text.contains("user:pass"))
        XCTAssertFalse(text.contains("router.local"))
        XCTAssertFalse(text.contains("35000"))
        XCTAssertTrue(text.contains("keep"))
    }

    func testSanitizerHandlesUnicodeLabelsAndScopedIPv6() {
        let text = DiagnosticLogSanitizer.text(
            "пароль: hunter2 сеть HomeWiFi мойроутер.local:35000 fe80::1%en0 410C"
        )
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertFalse(text.contains("HomeWiFi"))
        XCTAssertFalse(text.contains("мойроутер"))
        XCTAssertFalse(text.contains("35000"))
        XCTAssertFalse(text.contains("fe80::1%en0"))
        XCTAssertTrue(text.contains("410C"))
    }

    func testSanitizerHandlesMultilineAndEscapedJSONValues() {
        let text = DiagnosticLogSanitizer.text(
            "password: hunter2\\napi_key: key456\\n\"secret\": \"escaped\""
        )
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertFalse(text.contains("key456"))
        XCTAssertFalse(text.contains("escaped"))
        XCTAssertTrue(text.contains("[redacted-secret]"))
    }

    func testSanitizerKeepsFollowingOBDLineAfterMultilineSecret() {
        let text = DiagnosticLogSanitizer.text(
            "password: hunter2\n410C1AF8 ELM327 v1.5\napi_key: key456\n41 0C 1A F8"
        )
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertFalse(text.contains("key456"))
        XCTAssertTrue(text.contains("410C1AF8"))
        XCTAssertTrue(text.contains("ELM327 v1.5"))
        XCTAssertTrue(text.contains("41 0C 1A F8"))
        XCTAssertTrue(text.contains("[redacted-secret]"))
    }

    func testSanitizerBoundsAfterRedaction() {
        let text = DiagnosticLogSanitizer.message(
            String(repeating: "x", count: 2500) + " password: hunter2"
        )
        XCTAssertEqual(text.count, DiagnosticLogLimits.maxMessageLength)
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertTrue(text.hasSuffix("[truncated]"))
    }

    func testSanitizerRedactsBasicAndSchemeLessCredentials() {
        let text = DiagnosticLogSanitizer.text(
            "Authorization: Basic abc123 //user:pass@router:35000 keep 410C"
        )
        XCTAssertFalse(text.contains("abc123"))
        XCTAssertFalse(text.contains("user:pass"))
        XCTAssertFalse(text.contains("router"))
        XCTAssertFalse(text.contains("35000"))
        XCTAssertTrue(text.contains("keep"))
        XCTAssertTrue(text.contains("410C"))
    }

    func testSanitizerRedactsQuotedAndMultilineCredentialVariants() {
        let text = DiagnosticLogSanitizer.text(
            "router:35000\n\"PASSWORD\": \"hunter2\"\nssid:\n OfficeWiFi 410C"
        )
        XCTAssertFalse(text.contains("router"))
        XCTAssertFalse(text.contains("35000"))
        XCTAssertFalse(text.contains("hunter2"))
        XCTAssertFalse(text.contains("OfficeWiFi"))
        XCTAssertTrue(text.contains("410C"))
        XCTAssertTrue(text.contains("[redacted-secret]"))
    }
}
