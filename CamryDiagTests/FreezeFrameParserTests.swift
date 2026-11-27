import XCTest
@testable import CamryDiag

final class FreezeFrameParserTests: XCTestCase {
    func testMode02RequestUsesServicePIDAndFrame() {
        XCTAssertEqual(FreezeFrameCommand.make(pid: .rpm, frame: 0x00), "020C00")
        XCTAssertEqual(FreezeFrameCommand.make(pid: .coolant, frame: 0x01), "020501")
        XCTAssertEqual(FreezeFrameCommand.make(pid: .speed, frame: 0xFF), "020DFF")
    }

    func testMode02RequestRejectsUnknownPID() {
        XCTAssertNil(FreezeFrameCommand.parse("020E00"))
    }

    func testMode02RequestRejectsExtraPayload() {
        XCTAssertNil(FreezeFrameCommand.parse("020C0000"))
    }

    func testMode02RequestRejectsNonHexFrame() {
        XCTAssertNil(FreezeFrameCommand.parse("020CZZ"))
    }

    func testMode02RequestRejectsBareService() {
        XCTAssertNil(FreezeFrameCommand.parse("02"))
    }

    func testPositiveResponseIsParsed() throws {
        let parsed = try FreezeFrameParser.parse(
            "420C002080>",
            expectingPID: 0x0C,
            frame: 0x00
        )

        XCTAssertEqual(parsed.pid, 0x0C)
        XCTAssertEqual(parsed.frame, 0x00)
        XCTAssertEqual(parsed.payload, [0x20, 0x80])
        XCTAssertEqual(parsed.rawResponse, "420C002080>")
    }

    func testWrongPositiveServiceFails() {
        assertParseError(
            .wrongService(expected: 0x42, actual: 0x41),
            response: "410C002080>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testWrongPIDFails() {
        assertParseError(
            .wrongPID(expected: 0x0C, actual: 0x0D),
            response: "420D002080>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testWrongFrameFails() {
        assertParseError(
            .wrongFrame(expected: 0x00, actual: 0x01),
            response: "420C012080>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testEmptyPayloadFails() {
        assertParseError(
            .invalidPayloadLength(expected: 2, actual: 0),
            response: "420C00>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testTruncatedPayloadFails() {
        assertParseError(
            .invalidPayloadLength(expected: 2, actual: 1),
            response: "420C0020>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testExtraPayloadFails() {
        assertParseError(
            .invalidPayloadLength(expected: 2, actual: 3),
            response: "420C00208000>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testMalformedHexFails() {
        assertParseError(
            .malformed("Некорректный HEX-ответ адаптера."),
            response: "420C00GG80>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testNoDataFails() {
        assertParseError(.noData, response: "NO DATA>", pid: 0x0C, frame: 0x00)
    }

    func testNegativeResponseIncludesNRC() {
        assertParseError(
            .negativeResponse(nrc: 0x11),
            response: "7F0211>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testNegativeResponseWithWrongServiceFails() {
        assertParseError(
            .wrongService(expected: 0x02, actual: 0x01),
            response: "7F0111>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testCommandEchoIsIgnored() throws {
        let parsed = try FreezeFrameParser.parse(
            "020C00\r420C001160>",
            expectingPID: 0x0C,
            frame: 0x00
        )

        XCTAssertEqual(parsed.payload, [0x11, 0x60])
    }

    func testMultipleResponseLinesAreRejected() {
        assertParseError(
            .multipleResponses,
            response: "420C001160\r\n420C001170>",
            pid: 0x0C,
            frame: 0x00
        )
    }

    func testMultiplePromptFramesAreRejected() {
        XCTAssertThrowsError(
            try FreezeFrameParser.parse(
                responses: ["420C001160>", "420C001170>"],
                expectingPID: 0x0C,
                frame: 0x00
            )
        ) { error in
            XCTAssertEqual(error as? FreezeFrameParseError, .multipleResponses)
        }
    }

    func testZeroValuesArePreserved() throws {
        let parsed = try FreezeFrameParser.parse(
            "420C000000>",
            expectingPID: 0x0C,
            frame: 0x00
        )

        XCTAssertEqual(parsed.payload, [0x00, 0x00])
    }

    func testBoundaryRPMValueIsDecoded() throws {
        let parsed = try FreezeFrameParser.parse(
            "420C00FFFF>",
            expectingPID: 0x0C,
            frame: 0x00
        )

        XCTAssertEqual(try FreezeFrameDecoder.decode(parsed).value, 16_383.75)
    }

    func testBoundaryCoolantValueIsDecoded() throws {
        let parsed = try FreezeFrameParser.parse(
            "420500FF>",
            expectingPID: 0x05,
            frame: 0x00
        )

        XCTAssertEqual(try FreezeFrameDecoder.decode(parsed).value, 215)
    }

    func testBoundarySpeedValueIsDecoded() throws {
        let parsed = try FreezeFrameParser.parse(
            "420D00FF>",
            expectingPID: 0x0D,
            frame: 0x00
        )

        XCTAssertEqual(try FreezeFrameDecoder.decode(parsed).value, 255)
    }

    func testSupportBitmapDecodesFirstRange() throws {
        let parsed = try FreezeFrameParser.parse(
            "420000BE3EA813>",
            expectingPID: 0x00,
            frame: 0x00
        )
        let supported = try FreezeFrameParser.supportedPIDs(from: parsed)

        XCTAssertTrue(supported.contains(0x05))
        XCTAssertTrue(supported.contains(0x0C))
        XCTAssertTrue(supported.contains(0x0D))
    }

    func testMode01BitmapIsRejectedForMode02Support() {
        assertParseError(
            .wrongService(expected: 0x42, actual: 0x41),
            response: "4100BE3EA813>",
            pid: 0x00,
            frame: 0x00
        )
    }

    private func assertParseError(
        _ expected: FreezeFrameParseError,
        response: String,
        pid: UInt8,
        frame: UInt8,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try FreezeFrameParser.parse(
                response,
                expectingPID: pid,
                frame: frame
            ),
            file: file,
            line: line
        ) { error in
            XCTAssertEqual(error as? FreezeFrameParseError, expected, file: file, line: line)
        }
    }
}
