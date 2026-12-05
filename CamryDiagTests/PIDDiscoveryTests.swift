import XCTest
@testable import CamryDiag

final class PIDDiscoveryTests: XCTestCase {
    func testSequentialDiscoveryStopsWhenContinuationBitCleared() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4100BE1FA813>", for: "0100")
        session.setResponse("412000000000>", for: "0120")

        let result = await DiagnosticsUseCase(session: session).discoverSupportedPIDs()

        XCTAssertEqual(session.sentCommands, ["0100", "0120"])
        XCTAssertEqual(result.report.state, .completed)
        XCTAssertTrue(result.report.supportedPIDs.contains(0x20))
        XCTAssertEqual(result.report.processedRanges.count, 2)
        XCTAssertEqual(result.report.processedRanges[0].status, .completed(hasNextRange: true))
        XCTAssertEqual(result.report.processedRanges[1].status, .completed(hasNextRange: false))
        XCTAssertEqual(result.report.unconfirmedRanges, ["0140", "0160", "0180", "01A0", "01C0", "01E0"])
    }

    func testEveryRangeIsQueriedWhenEachBitmapContinues() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410000000001>", for: "0100")
        session.setResponse("412000000001>", for: "0120")
        session.setResponse("414000000001>", for: "0140")
        session.setResponse("416000000001>", for: "0160")
        session.setResponse("418000000001>", for: "0180")
        session.setResponse("41A000000001>", for: "01A0")
        session.setResponse("41C000000001>", for: "01C0")
        session.setResponse("41E000000000>", for: "01E0")

        let result = await DiagnosticsUseCase(session: session).discoverSupportedPIDs()

        XCTAssertEqual(
            session.sentCommands,
            ["0100", "0120", "0140", "0160", "0180", "01A0", "01C0", "01E0"]
        )
        XCTAssertEqual(result.report.state, .completed)
        XCTAssertEqual(result.report.supportedPIDs, [0x20, 0x40, 0x60, 0x80, 0xA0, 0xC0, 0xE0])
        XCTAssertTrue(result.report.unconfirmedRanges.isEmpty)
    }

    func testNoDataOnFirstRangeFailsDiscovery() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.noData(), for: "0100")

        let result = await DiagnosticsUseCase(session: session).discoverSupportedPIDs()

        XCTAssertEqual(result.report.state, .failed(.noData(nil)))
        XCTAssertEqual(result.report.failure, .noData(nil))
        XCTAssertTrue(result.report.processedRanges.isEmpty)
        XCTAssertEqual(result.report.unconfirmedRanges.count, 8)
    }

    func testNoDataOnLaterRangePartiallyDiscovers() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410000000001>", for: "0100")
        session.setError(ELMError.noData(), for: "0120")

        let result = await DiagnosticsUseCase(session: session).discoverSupportedPIDs()

        XCTAssertEqual(result.report.state, .partiallyDiscovered(.noData(nil)))
        XCTAssertEqual(result.report.processedRanges.count, 1)
        XCTAssertEqual(result.report.unconfirmedRanges.first, "0120")
        XCTAssertEqual(result.report.availability(for: 0x20), .supported)
        XCTAssertEqual(result.report.availability(for: 0x40), .unknown)
    }

    func testWrongPIDRecordsProtocolFailure() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("412000000000>", for: "0100")

        let result = await DiagnosticsUseCase(session: session).discoverSupportedPIDs()

        XCTAssertEqual(result.report.state, .failed(.wrongPID(expected: 0x00, actual: 0x20)))
        XCTAssertEqual(result.report.failure, .wrongPID(expected: 0x00, actual: 0x20))
        XCTAssertEqual(result.report.unconfirmedRanges.count, 8)
    }

    func testCacheDistinguishesUnsupportedFromUnknown() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410000000000>", for: "0100")
        let useCase = DiagnosticsUseCase(session: session)

        let result = await useCase.discoverSupportedPIDs()

        XCTAssertEqual(result.report.state, .completed)
        XCTAssertTrue(result.report.supportedPIDs.isEmpty)
        XCTAssertEqual(useCase.pidSupportCache.availability(for: 0x0C), .unsupported)
        XCTAssertEqual(useCase.pidSupportCache.availability(for: 0x42), .unknown)
    }

    func testLiveDataSkipsPIDsKnownAsUnsupported() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4100B61FA813>", for: "0100")
        let useCase = DiagnosticsUseCase(session: session)
        _ = await useCase.discoverSupportedPIDs()
        let commandsAfterDiscovery = session.sentCommands.count

        session.setResponse("410C1AF8>", for: "010C")
        session.setResponse("410D3C>", for: "010D")
        let result = try await useCase.refreshLiveData()

        XCTAssertEqual(
            Array(session.sentCommands.dropFirst(commandsAfterDiscovery)),
            ["010C", "010D"]
        )
        XCTAssertEqual(result.snapshot.rpm, 1726)
        XCTAssertNil(result.snapshot.coolant)
        XCTAssertEqual(result.snapshot.speed, 60)
    }

    func testTruncatedBitmapIsProtocolFailure() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4100BE1FA8>", for: "0100")

        let result = await DiagnosticsUseCase(session: session).discoverSupportedPIDs()

        XCTAssertEqual(
            result.report.failure,
            .malformedResponse("Некорректная длина bitmap: 5 байт.")
        )
        XCTAssertEqual(result.report.state, .failed(.malformedResponse("Некорректная длина bitmap: 5 байт.")))
    }
}
