import XCTest
@testable import CamryDiag

final class DiagnosticsUseCaseTests: XCTestCase {
    func testConnectInitializesAdapterAndReturnsTypedReport() async throws {
        let session = FakeDiagnosticSession()
        session.setInitializeResult(.success(ELMInitializationFixtures.successfulReport()))

        let result = try await DiagnosticsUseCase(session: session).connect(
            host: "adapter.invalid",
            port: 35000
        )

        XCTAssertEqual(result.report.state, .initialized)
        XCTAssertEqual(result.report.adapterIdentification, ELMInitializationFixtures.adapterIdentification)
        XCTAssertEqual(result.report.protocolBefore, ELMInitializationFixtures.protocolDescription)
        XCTAssertEqual(result.report.protocolAfter, ELMInitializationFixtures.protocolDescription)
        XCTAssertEqual(result.report.ecuCommunication, .responded)
        XCTAssertTrue(result.log.text.contains("0100: 4100BE3EA813>"))
        XCTAssertEqual(session.connectCalls.count, 1)
        XCTAssertEqual(session.connectCalls.first?.host, "adapter.invalid")
        XCTAssertEqual(session.connectCalls.first?.port, 35000)
    }

    func testRefreshLiveDataUsesOnlyConfiguredOBDCommands() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410C1AF8>", for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let result = try await DiagnosticsUseCase(session: session).refreshLiveData()

        XCTAssertEqual(result.snapshot.rpm, 1726)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertEqual(result.snapshot.speed, 60)
        XCTAssertEqual(result.snapshot.parameters.count, 3)
        XCTAssertEqual(session.sentCommands, ["010C", "0105", "010D"])
    }

    func testUnsupportedPIDIsNilInsteadOfZero() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410C>", for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let result = try await DiagnosticsUseCase(session: session).refreshLiveData()

        XCTAssertNil(result.snapshot.rpm)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertEqual(result.snapshot.speed, 60)
    }

    func testReadCodesEmptyState() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)

        let result = try await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result.state, .empty)
        XCTAssertEqual(session.sentCommands, ["03"])
    }

    func testReadCodesDecodesCapturedResponse() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4302013304200000>", for: OBDCommand.readCodes.rawValue)

        let result = try await DiagnosticsUseCase(session: session).readCodes()

        guard case .codes(let codes) = result.state else {
            return XCTFail("Expected .codes, got \(result.state)")
        }
        XCTAssertEqual(codes.map(\.code), ["P0133", "P0420"])
    }

    func testAdapterErrorIsMappedToDomainFailure() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.adapterError("CAN ERROR"), for: OBDCommand.readCodes.rawValue)

        do {
            _ = try await DiagnosticsUseCase(session: session).readCodes()
            XCTFail("Expected DiagnosticFailure")
        } catch {
            XCTAssertEqual(error as? DiagnosticFailure, .adapter("CAN ERROR"))
        }
    }
}
