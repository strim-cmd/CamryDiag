import XCTest
@testable import CamryDiag

final class DomainStateTests: XCTestCase {
    func testDTCReadStatesAreDistinct() {
        XCTAssertNotEqual(DTCReadState.notRead, .empty)
        XCTAssertNotEqual(DTCReadState.empty, .codes([DiagnosticCode(code: "P0133")]))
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
