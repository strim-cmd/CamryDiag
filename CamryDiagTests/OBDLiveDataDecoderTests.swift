import XCTest
@testable import CamryDiag

final class OBDLiveDataDecoderTests: XCTestCase {
    func testSyntheticFixtureRPMDecodes() throws {
        let decoded = try OBDLiveDataDecoder.decode(.engineRPM, from: "410C1AF8>")

        XCTAssertEqual(decoded.value, 1726)
        XCTAssertEqual(decoded.unit, "rpm")
        XCTAssertEqual(decoded.id, .engineRPM)
        XCTAssertEqual(decoded.rawBytes, [0x41, 0x0C, 0x1A, 0xF8])
        XCTAssertEqual(decoded.decoderID, "obd.decoder.mode01.pid0C")
    }

    func testSyntheticFixtureCoolantDecodes() throws {
        let decoded = try OBDLiveDataDecoder.decode(.coolantTemperature, from: "410538>")

        XCTAssertEqual(decoded.value, 16)
        XCTAssertEqual(decoded.unit, "°C")
        XCTAssertEqual(decoded.decoderID, "obd.decoder.mode01.pid05")
    }

    func testSyntheticFixtureSpeedDecodes() throws {
        let decoded = try OBDLiveDataDecoder.decode(.vehicleSpeed, from: "410D3C>")

        XCTAssertEqual(decoded.value, 60)
        XCTAssertEqual(decoded.unit, "km/h")
        XCTAssertEqual(decoded.decoderID, "obd.decoder.mode01.pid0D")
    }

    func testTruncatedPayloadRejected() {
        assertDecoderError(
            .invalidPayloadLength(expected: 4, actual: 3),
            id: .engineRPM,
            response: "410C1A>"
        )
    }

    func testEmptyPayloadRejected() {
        assertDecoderError(
            .invalidPayloadLength(expected: 4, actual: 2),
            id: .engineRPM,
            response: "410C>"
        )
    }

    func testEmptyResponseRejected() {
        assertDecoderError(.emptyResponse, id: .engineRPM, response: "")
    }

    func testMultipleResponsesRejected() {
        assertDecoderError(
            .multipleResponses,
            id: .engineRPM,
            response: "410C1AF8\n410C1AF9>"
        )
    }

    func testWrongServiceRejected() {
        assertDecoderError(
            .invalidService(actual: 0x51),
            id: .engineRPM,
            response: "510C1AF8>"
        )
    }

    func testWrongEchoedPIDRejected() {
        assertDecoderError(
            .wrongPID(expected: 0x0C, actual: 0x0D),
            id: .engineRPM,
            response: "410D1AF8>"
        )
    }

    func testRPMPercentageBoundaryDecodes() throws {
        let decoded = try OBDLiveDataDecoder.decode(.engineRPM, from: "410CFFFF>")

        XCTAssertEqual(decoded.value, 16_383.75)
    }

    func testCoolantStandardBoundariesDecode() throws {
        let minimum = try OBDLiveDataDecoder.decode(.coolantTemperature, from: "410500>")
        let maximum = try OBDLiveDataDecoder.decode(.coolantTemperature, from: "4105FF>")

        XCTAssertEqual(minimum.value, -40)
        XCTAssertEqual(maximum.value, 215)
    }

    func testSpeedBoundaryDecodes() throws {
        let decoded = try OBDLiveDataDecoder.decode(.vehicleSpeed, from: "410DFF>")

        XCTAssertEqual(decoded.value, 255)
    }

    func testValueOutsideRangeRejected() throws {
        let upperBoundMetadata = rpmMetadata(minimum: 0, maximum: 1000)

        XCTAssertThrowsError(
            try OBDLiveDataDecoder.decode(metadata: upperBoundMetadata, from: "410C1AF8>")
        ) { error in
            XCTAssertEqual(
                error as? OBDLiveDataDecoderError,
                .valueOutOfRange(value: 1726, minimum: 0, maximum: 1000)
            )
        }

        let catalogDecoded = try OBDLiveDataDecoder.decode(.engineRPM, from: "410C1AF8>")
        XCTAssertEqual(catalogDecoded.value, 1726)

        let accepted = try OBDLiveDataDecoder.decode(metadata: upperBoundMetadata, from: "410C07D0>")
        XCTAssertEqual(accepted.value, 500)

        let lowerBoundMetadata = rpmMetadata(minimum: 2000, maximum: 20_000)
        XCTAssertThrowsError(
            try OBDLiveDataDecoder.decode(metadata: lowerBoundMetadata, from: "410C0000>")
        ) { error in
            XCTAssertEqual(
                error as? OBDLiveDataDecoderError,
                .valueOutOfRange(value: 0, minimum: 2000, maximum: 20_000)
            )
        }

        XCTAssertThrowsError(
            try OBDLiveDataDecoder.decode(metadata: upperBoundMetadata, from: "410C1A>")
        ) { error in
            XCTAssertEqual(
                error as? OBDLiveDataDecoderError,
                .invalidPayloadLength(expected: 4, actual: 3)
            )
        }
    }

    func testNoDataIsDecoderError() {
        assertDecoderError(.noData, id: .engineRPM, response: "NO DATA>")
    }

    func testNegativeResponseIsDecoderError() {
        assertDecoderError(.negativeResponse, id: .engineRPM, response: "7F0C11>")
    }

    func testInvalidHexDoesNotCrash() {
        assertDecoderError(
            .malformed("Некорректный HEX-ответ адаптера."),
            id: .engineRPM,
            response: "410CZZZZ>"
        )
    }

    func testNotImplementedMetadataDoesNotPretendToBeDecoder() {
        let base = OBDMetadataCatalog.metadata(for: .engineRPM)!
        let metadata = OBDPIDMetadata(
            id: base.id,
            standard: base.standard,
            technical: OBDTechnicalMetadata(
                identifier: base.technical.identifier,
                command: base.technical.command,
                valueKind: base.technical.valueKind,
                decoderStatus: .notImplemented("synthetic fixture")
            ),
            presentation: base.presentation
        )

        XCTAssertFalse(metadata.isFullyImplemented)
        XCTAssertThrowsError(try OBDLiveDataDecoder.decode(metadata: metadata, from: "410C1AF8>")) { error in
            XCTAssertEqual(
                error as? OBDLiveDataDecoderError,
                .decoderNotImplemented("synthetic fixture")
            )
        }
    }

    private func rpmMetadata(minimum: Double, maximum: Double) -> OBDPIDMetadata {
        let base = OBDMetadataCatalog.metadata(for: .engineRPM)!
        return OBDPIDMetadata(
            id: base.id,
            standard: OBDStandardDefinition(
                service: base.standard.service,
                pid: base.standard.pid,
                payloadByteCount: base.standard.payloadByteCount,
                unit: base.standard.unit,
                minimum: minimum,
                maximum: maximum,
                formula: base.standard.formula,
                specification: "synthetic fixture"
            ),
            technical: base.technical,
            presentation: base.presentation
        )
    }

    private func assertDecoderError(
        _ expected: OBDLiveDataDecoderError,
        id: OBDParameterID,
        response: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try OBDLiveDataDecoder.decode(id, from: response),
            "synthetic fixture: \(response)",
            file: file,
            line: line
        ) { error in
            XCTAssertEqual(error as? OBDLiveDataDecoderError, expected, file: file, line: line)
        }
    }
}
