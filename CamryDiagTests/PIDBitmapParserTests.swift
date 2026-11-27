import XCTest
@testable import CamryDiag

final class PIDBitmapParserTests: XCTestCase {
    func testRange00UsesMSBFirstBitOrder() throws {
        let bitmap = try OBDParser.supportedPIDBitmap("4100BE1FA813>", for: .range00)

        XCTAssertEqual(bitmap.supportedPIDs, [
            0x01, 0x03, 0x04, 0x05, 0x06, 0x07,
            0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11,
            0x13, 0x15, 0x1C, 0x1F, 0x20
        ])
        XCTAssertTrue(bitmap.hasNextRange)
    }

    func testStage41ProbeFixtureDecodesWithoutInventingGaps() throws {
        let bitmap = try OBDParser.supportedPIDBitmap("4100BE3EA813>", for: .range00)

        XCTAssertEqual(bitmap.supportedPIDs, [
            0x01, 0x03, 0x04, 0x05, 0x06, 0x07,
            0x0B, 0x0C, 0x0D, 0x0E, 0x0F,
            0x11, 0x13, 0x15, 0x1C, 0x1F, 0x20
        ])
        XCTAssertTrue(bitmap.hasNextRange)
    }

    func testSequentialRangeMetadataAndContinuation() {
        let expected: [(OBDPIDRange, String, UInt8, UInt8, OBDPIDRange?)] = [
            (.range00, "0100", 0x01, 0x20, .range20),
            (.range20, "0120", 0x21, 0x40, .range40),
            (.range40, "0140", 0x41, 0x60, .range60),
            (.range60, "0160", 0x61, 0x80, .range80),
            (.range80, "0180", 0x81, 0xA0, .rangeA0),
            (.rangeA0, "01A0", 0xA1, 0xC0, .rangeC0),
            (.rangeC0, "01C0", 0xC1, 0xE0, .rangeE0),
            (.rangeE0, "01E0", 0xE1, 0xFF, nil)
        ]

        XCTAssertEqual(OBDPIDRange.allCases.count, expected.count)
        for (index, range) in OBDPIDRange.allCases.enumerated() {
            let expectation = expected[index]
            XCTAssertEqual(range, expectation.0)
            XCTAssertEqual(range.commandString, expectation.1)
            XCTAssertEqual(range.firstPID, expectation.2)
            XCTAssertEqual(range.lastPID, expectation.3)
            XCTAssertEqual(range.next, expectation.4)
        }
    }

    func testWrongPIDRejected() {
        XCTAssertEqual(
            bitmapError("412000000000>", for: .range00),
            .wrongPID(expected: 0x00, actual: 0x20)
        )
    }

    func testTruncatedBitmapRejected() {
        XCTAssertEqual(
            bitmapError("4100BE1FA8>", for: .range00),
            .invalidLength(5)
        )
    }

    func testOversizedBitmapRejected() {
        XCTAssertEqual(
            bitmapError("4100BE1FA81300>", for: .range00),
            .invalidLength(7)
        )
    }

    func testNegativeResponseRejected() {
        XCTAssertEqual(
            bitmapError("7F0111>", for: .range00),
            .negativeResponse
        )
    }

    func testNoDataRejected() {
        XCTAssertEqual(
            bitmapError("NO DATA>", for: .range00),
            .noData
        )
    }

    func testZeroBitmapIsValidWithoutSupportedPIDs() throws {
        let bitmap = try OBDParser.supportedPIDBitmap("410000000000>", for: .range00)

        XCTAssertEqual(bitmap.supportedPIDs, [])
        XCTAssertFalse(bitmap.hasNextRange)
    }

    func testFinalRangeReservedContinuationBitRejected() {
        XCTAssertEqual(
            bitmapError("41E000000001>", for: .rangeE0),
            .reservedContinuationSet
        )
    }

    func testSpacedBitmapResponseDecodes() throws {
        let bitmap = try OBDParser.supportedPIDBitmap("41 00 BE 1F A8 13>", for: .range00)

        XCTAssertEqual(bitmap.supportedPIDs.count, 17)
        XCTAssertTrue(bitmap.hasNextRange)
    }

    private func bitmapError(
        _ response: String,
        for range: OBDPIDRange
    ) -> OBDPIDBitmapError? {
        do {
            _ = try OBDParser.supportedPIDBitmap(response, for: range)
            return nil
        } catch let error as OBDPIDBitmapError {
            return error
        } catch {
            return .malformedResponse(String(describing: error))
        }
    }
}
