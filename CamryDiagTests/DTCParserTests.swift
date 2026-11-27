import XCTest
@testable import CamryDiag

final class DTCParserTests: XCTestCase {
    func testStoredServiceParsesTwoCodes() throws {
        let parsed = try DTCParser.parse("4302013304200000>", for: .stored)

        XCTAssertEqual(parsed.service, .stored)
        XCTAssertEqual(parsed.codes.map(\.code), ["P0133", "P0420"])
        XCTAssertEqual(parsed.codes.map(\.service), [.stored, .stored])
    }

    func testPendingServiceParsesWith47() throws {
        let parsed = try DTCParser.parse("4701013300000000>", for: .pending)

        XCTAssertEqual(parsed.service, .pending)
        XCTAssertEqual(parsed.codes.map(\.code), ["P0133"])
        XCTAssertEqual(parsed.codes.map(\.category), [.pending])
    }

    func testPermanentServiceParsesWith4A() throws {
        let parsed = try DTCParser.parse("4A01010100000000>", for: .permanent)

        XCTAssertEqual(parsed.service, .permanent)
        XCTAssertEqual(parsed.codes.map(\.code), ["P0101"])
        XCTAssertEqual(parsed.codes.map(\.category), [.permanent])
    }

    func testSpacedCRLFPayloadParses() throws {
        let parsed = try DTCParser.parse("43 02 01 33 04 20 00 00\r\n>", for: .stored)

        XCTAssertEqual(parsed.codes.map(\.code), ["P0133", "P0420"])
    }

    func testWrongPositiveServiceFails() {
        assertParseError(
            .wrongService(expected: 0x43, actual: 0x41),
            response: "4101013300000000>",
            service: .stored
        )
    }

    func testNegativeResponseIncludesNRC() {
        assertParseError(
            .negativeResponse(nrc: 0x11),
            response: "7F0311>",
            service: .stored
        )
    }

    func testNoDataIsNotEmpty() {
        assertParseError(.noData, response: "NO DATA>", service: .stored)
    }

    func testAdapterErrorIsNotParsedAsCodes() {
        assertParseError(
            .adapterError("CAN ERROR"),
            response: "CAN ERROR>",
            service: .stored
        )
    }

    func testEmptyPositiveResponseIsEmpty() throws {
        let parsed = try DTCParser.parse("4300000000000000>", for: .stored)

        XCTAssertTrue(parsed.codes.isEmpty)
    }

    func testZeroCountWithAllZeroPaddingIsEmpty() throws {
        let parsed = try DTCParser.parse("43 00 00 00 00 00>", for: .stored)

        XCTAssertTrue(parsed.codes.isEmpty)
    }

    func testZeroCountWithNonzeroPayloadFails() {
        assertParseError(
            .dtcCountMismatch(expected: 0, actual: 2),
            response: "4300000133000000>",
            service: .stored
        )
    }

    func testOddCompactHexFails() {
        assertParseError(
            .invalidHex,
            response: "430101330000000>",
            service: .stored
        )
    }

    func testOddPayloadAfterDeclaredDTCFails() {
        assertParseError(
            .oddPayloadLength(5),
            response: "43 01 01 33 00 00 00 00 01>",
            service: .stored
        )
    }

    func testTruncatedFrameFailsWithoutCodes() {
        assertParseError(
            .truncatedDTC,
            response: "430301330000>",
            service: .stored
        )
    }

    func testZeroDTCInsideDeclaredPayloadFails() {
        assertParseError(
            .dtcCountMismatch(expected: 2, actual: 1),
            response: "4302013300000000>",
            service: .stored
        )
    }

    func testNonZeroPaddingFails() {
        assertParseError(
            .dtcCountMismatch(expected: 1, actual: 2),
            response: "4301013304200000>",
            service: .stored
        )
    }

    func testDTCByteDecodingCoversAllFamilies() throws {
        let parsed = try DTCParser.parse("43050133042040108011C001>", for: .stored)

        XCTAssertEqual(
            parsed.codes.map(\.code),
            ["P0133", "P0420", "C0010", "B0011", "U0001"]
        )
    }

    func testRawNumericValueAndCategoryArePreserved() throws {
        let parsed = try DTCParser.parse("4701C00100000000>", for: .pending)

        guard let code = parsed.codes.first else {
            return XCTFail("Expected one parsed DTC")
        }
        XCTAssertEqual(code.code, "U0001")
        XCTAssertEqual(code.rawValue, 0xC001)
        XCTAssertEqual(code.rawValue.hex, "C001")
        XCTAssertEqual(code.category, .pending)
        XCTAssertEqual(code.service, .pending)
    }

    func testTwoResponsesAreRejectedInsteadOfMerged() {
        do {
            _ = try DTCParser.parse(
                responses: ["4301013300000000>", "4301042000000000>"],
                for: .stored
            )
            XCTFail("Expected multipleResponses")
        } catch let error as DTCParseError {
            XCTAssertEqual(error, .multipleResponses)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testCombinedPromptFramesAreRejectedInsteadOfMerged() {
        assertParseError(
            .multipleResponses,
            response: "4301013300000000>4301042000000000>",
            service: .stored
        )
    }

    func testRawResponseBoundariesArePreserved() throws {
        let response = "43 01 01 33 00 00>"
        let parsed = try DTCParser.parse(response, for: .stored)

        XCTAssertEqual(parsed.rawResponses, [response])
    }

    func testSourceIsUnknownWhenHeadersDisabled() throws {
        let parsed = try DTCParser.parse("4301013300000000>", for: .stored)

        XCTAssertEqual(parsed.source, .unknown(headersDisabled: true))
        XCTAssertEqual(parsed.codes.first?.source, .unknown(headersDisabled: true))
        XCTAssertEqual(parsed.codes.first?.source.displayText, "неизвестен (ATH0)")
    }

    private func assertParseError(
        _ expected: DTCParseError,
        response: String,
        service: DTCService,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        do {
            _ = try DTCParser.parse(response, for: service)
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch let error as DTCParseError {
            XCTAssertEqual(error, expected, file: file, line: line)
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }
}
