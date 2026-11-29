import XCTest
@testable import CamryDiag

final class DomainStateTests: XCTestCase {
    func testDTCReadStatesAreDistinct() {
        XCTAssertNotEqual(DTCReadState.notRead, .reading)
        XCTAssertNotEqual(DTCReadState.reading, .success([DiagnosticCode(code: "P0133")]))
        XCTAssertNotEqual(DTCReadState.success([]), .empty)
        XCTAssertNotEqual(DTCReadState.empty, .unavailable("NO DATA"))
        XCTAssertNotEqual(DTCReadState.unavailable("NO DATA"), .failed(.invalidResponse("malformed")))
    }

    func testPIDSupportStatesAreDistinct() {
        XCTAssertNotEqual(PIDSupportState.notDiscovered, .discovering)
        XCTAssertNotEqual(PIDSupportState.completed, .partiallyDiscovered(.noData(nil)))
        XCTAssertNotEqual(PIDSupportState.failed(.noData(nil)), .partiallyDiscovered(.noData(nil)))
    }

    func testPIDSupportFailureDescriptionSanitizesRawResponse() {
        let failure = PIDSupportFailure.noData("Нет ответа 127.0.0.1:35000 password: hunter2")
        let description = failure.description
        XCTAssertTrue(description.contains("Нет ответа ECU"))
        XCTAssertFalse(description.contains("127.0.0.1"))
        XCTAssertFalse(description.contains("35000"))
        XCTAssertFalse(description.contains("hunter2"))
    }

    func testDiagnosticFailureDescriptions() {
        XCTAssertEqual(
            DiagnosticFailure.notConnected.errorDescription,
            "Нет подключения к адаптеру."
        )
        XCTAssertEqual(
            DiagnosticFailure.adapter("CAN ERROR").errorDescription,
            "Ошибка адаптера: CAN ERROR"
        )
        XCTAssertEqual(
            DiagnosticFailure.invalidResponse("410C>").errorDescription,
            "Некорректный ответ: 410C>"
        )
    }
}
