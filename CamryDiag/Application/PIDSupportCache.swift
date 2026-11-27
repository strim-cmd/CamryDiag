import Foundation

final class PIDSupportCache: @unchecked Sendable {
    private let lock = NSLock()
    private var currentReport: PIDSupportReport = .notDiscovered

    func report() -> PIDSupportReport {
        lock.lock()
        defer { lock.unlock() }
        return currentReport
    }

    func update(_ report: PIDSupportReport) {
        lock.lock()
        currentReport = report
        lock.unlock()
    }

    func reset() {
        update(.notDiscovered)
    }

    func supportStatus(for pid: UInt8) -> PIDSupportStatus {
        report().supportStatus(for: pid)
    }

    func availability(for pid: UInt8) -> PIDAvailability {
        report().availability(for: pid)
    }
}
