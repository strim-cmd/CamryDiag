import XCTest
@testable import CamryDiag

final class PIDAvailabilityTests: XCTestCase {
    func testSupportedAccordingToDiscovery() {
        let report = completedReport(supported: [0x0C])

        XCTAssertEqual(report.supportStatus(for: 0x0C), .supported)
        XCTAssertEqual(report.availability(for: 0x0C), .supported)
    }

    func testUnsupportedAccordingToDiscovery() {
        let report = completedReport(supported: [])

        XCTAssertEqual(report.supportStatus(for: 0x0C), .unsupported)
        XCTAssertEqual(report.availability(for: 0x0C), .unsupported)
    }

    func testUnknownWhenNoProcessedRangeContainsPID() {
        let report = completedReport(supported: [], processed: [])

        XCTAssertEqual(report.supportStatus(for: 0x42), .unknown)
        XCTAssertEqual(report.availability(for: 0x42), .unknown)
    }

    func testNotDiscoveredBeforeDiscovery() {
        let report = PIDSupportReport.notDiscovered

        XCTAssertEqual(report.supportStatus(for: 0x0C), .notDiscovered)
        XCTAssertEqual(report.availability(for: 0x0C), .notDiscovered)
    }

    func testPartiallyDiscoveredIsNotReportedAsComplete() {
        let report = PIDSupportReport(
            state: .partiallyDiscovered(.noData(nil)),
            supportedPIDs: [0x0C],
            processedRanges: [],
            unconfirmedRanges: ["0120"],
            failure: .noData(nil),
            discoveredAt: nil
        )

        XCTAssertEqual(report.supportStatus(for: 0x0C), .discoveryIncomplete(.noData(nil)))
        XCTAssertEqual(report.availability(for: 0x0C), .discoveryIncomplete(.noData(nil)))
    }

    func testNoDataReadDoesNotBecomeUnsupported() async throws {
        let session = supportedDiscoverySession()
        session.setError(ELMError.noData(), for: "010C")
        let useCase = DiagnosticsUseCase(session: session)
        _ = await useCase.discoverSupportedPIDs()

        let result = try await useCase.refreshLiveData()
        let reading = result.snapshot.parameters[.engineRPM]!

        XCTAssertEqual(reading.support, .supported)
        XCTAssertEqual(useCase.pidSupportCache.supportStatus(for: 0x0C), .supported)
        XCTAssertEqual(reading.availability, .readError("Адаптер не получил ответа от ECU."))
    }

    func testTimeoutDoesNotBecomeUnsupported() async throws {
        let session = supportedDiscoverySession()
        session.setError(ELMError.timeout("synthetic timeout"), for: "010C")
        let useCase = DiagnosticsUseCase(session: session)
        _ = await useCase.discoverSupportedPIDs()

        let result = try await useCase.refreshLiveData()
        let reading = result.snapshot.parameters[.engineRPM]!

        XCTAssertEqual(reading.support, .supported)
        XCTAssertEqual(useCase.pidSupportCache.supportStatus(for: 0x0C), .supported)
        XCTAssertEqual(reading.availability, .readError("synthetic timeout"))
    }

    func testMalformedResponseDoesNotBecomeUnsupported() async throws {
        let session = supportedDiscoverySession()
        session.setResponse("410C1AF>", for: "010C")
        let useCase = DiagnosticsUseCase(session: session)
        _ = await useCase.discoverSupportedPIDs()

        let result = try await useCase.refreshLiveData()
        let reading = result.snapshot.parameters[.engineRPM]!

        XCTAssertEqual(reading.support, .supported)
        XCTAssertEqual(useCase.pidSupportCache.supportStatus(for: 0x0C), .supported)
        if case .readError = reading.availability {
        } else {
            return XCTFail("Expected readError, got \(reading.availability)")
        }
    }

    func testReadErrorDoesNotChangeUnknownSupport() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.noData(), for: "010C")
        let useCase = DiagnosticsUseCase(session: session)
        useCase.pidSupportCache.update(completedReport(supported: [], processed: []))

        let result = try await useCase.refreshLiveData()
        let reading = result.snapshot.parameters[.engineRPM]!

        XCTAssertEqual(reading.support, .unknown)
        XCTAssertEqual(useCase.pidSupportCache.supportStatus(for: 0x0C), .unknown)
        XCTAssertEqual(reading.availability, .readError("Адаптер не получил ответа от ECU."))
    }

    func testUnsupportedPIDIsNotSentToAdapter() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4100B6100000>", for: "0100")
        session.setResponse("410C1AF8>", for: "010C")
        let useCase = DiagnosticsUseCase(session: session)
        _ = await useCase.discoverSupportedPIDs()
        let countAfterDiscovery = session.sentCommands.count

        let result = try await useCase.refreshLiveData()

        XCTAssertEqual(
            Array(session.sentCommands.dropFirst(countAfterDiscovery)),
            ["010C"]
        )
        XCTAssertEqual(result.snapshot.parameters[.coolantTemperature]?.support, .unsupported)
        XCTAssertEqual(result.snapshot.parameters[.coolantTemperature]?.availability, .unavailable(
            "PID 05 подтверждён как неподдерживаемый; запрос пропущен."
        ))
        XCTAssertNil(result.snapshot.coolant)
    }

    private func supportedDiscoverySession() -> FakeDiagnosticSession {
        let session = FakeDiagnosticSession()
        session.setResponse("4100BE1FA813>", for: "0100")
        session.setResponse("412000000000>", for: "0120")
        return session
    }

    private func completedReport(
        supported: [UInt8],
        processed: [PIDRangeDiscovery]? = nil
    ) -> PIDSupportReport {
        PIDSupportReport(
            state: .completed,
            supportedPIDs: supported,
            processedRanges: processed ?? [
                PIDRangeDiscovery(
                    command: "0100",
                    firstPID: 0x01,
                    lastPID: 0x20,
                    status: .completed(hasNextRange: false),
                    rawResponse: "synthetic fixture"
                )
            ],
            unconfirmedRanges: [],
            failure: nil,
            discoveredAt: nil
        )
    }
}
