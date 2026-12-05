import XCTest
@testable import CamryDiag

final class OBDParserFixtureTests: XCTestCase {
    func testAllCapturedFixturesVerify() throws {
        try OBDParserFixtures.verify()
    }

    func testResponseByteFixtures() {
        for fixture in OBDParserFixtures.byteCases {
            let actual: Result<[UInt8], OBDParseError>
            do {
                actual = .success(try OBDParser.responseBytes(from: fixture.response))
            } catch let error as OBDParseError {
                actual = .failure(error)
            } catch {
                return XCTFail("\(fixture.name): unexpected error \(error)")
            }
            XCTAssertEqual(actual, fixture.expected, fixture.name)
        }
    }

    func testDTCCaseFixtures() {
        for fixture in OBDParserFixtures.dtcCases {
            let actual: Result<[String], OBDParseError>
            do {
                actual = .success(try OBDParser.parseDTCCodes(fixture.response))
            } catch let error as OBDParseError {
                actual = .failure(error)
            } catch {
                return XCTFail("\(fixture.name): unexpected error \(error)")
            }
            XCTAssertEqual(actual, fixture.expected, fixture.name)
        }
    }

    func testPIDCaseFixtures() {
        for fixture in OBDParserFixtures.pidCases {
            XCTAssertEqual(OBDParser.parseRPM(fixture.response), fixture.expected, fixture.name)
        }
    }

    func testCoolantAndSpeedFixtures() {
        for fixture in OBDParserFixtures.coolantCases {
            XCTAssertEqual(OBDParser.parseCoolant(fixture.response), fixture.expected, fixture.name)
        }
        for fixture in OBDParserFixtures.speedCases {
            XCTAssertEqual(OBDParser.parseSpeed(fixture.response), fixture.expected, fixture.name)
        }
    }

    func testPIDBitmapCaseFixtures() {
        for fixture in OBDParserFixtures.pidBitmapCases {
            let actual: Result<OBDPIDBitmap, OBDPIDBitmapError>
            do {
                actual = .success(try OBDParser.supportedPIDBitmap(fixture.response, for: fixture.range))
            } catch let error as OBDPIDBitmapError {
                actual = .failure(error)
            } catch {
                return XCTFail("\(fixture.name): unexpected error \(error)")
            }
            XCTAssertEqual(actual, fixture.expected, fixture.name)
        }
    }

    func testTruncatedRPMResponseDoesNotCrash() {
        XCTAssertNil(OBDParser.parseRPM("410C1A>"))
    }
}
