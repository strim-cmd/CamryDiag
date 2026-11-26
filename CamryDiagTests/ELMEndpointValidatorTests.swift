import XCTest
@testable import CamryDiag

final class ELMEndpointValidatorTests: XCTestCase {
    func testAllowsLocalIPv4() {
        for host in ["10.0.0.1", "127.0.0.1", "169.254.1.2", "192.168.0.10", "172.16.0.1", "172.31.255.254"] {
            XCTAssertTrue(ELMEndpointValidator.isAllowed(host: host), host)
        }
    }

    func testAllowsLocalNamesAndIPv6() {
        for host in ["localhost", "adapter.local", "adapter.local.", "::1", "fc00::1", "fd00::1", "fe80::1%en0"] {
            XCTAssertTrue(ELMEndpointValidator.isAllowed(host: host), host)
        }
    }

    func testRejectsPublicAndMalformedHosts() {
        for host in ["", "example.com", "8.8.8.8", "172.32.0.1", "192.169.0.1", "2001:db8::1", "10.0.0.999"] {
            XCTAssertFalse(ELMEndpointValidator.isAllowed(host: host), host)
        }
    }
}
