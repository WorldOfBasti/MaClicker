import XCTest

final class ClickAccessTests: XCTestCase {
    private func guide(_ major: Int, _ minor: Int, _ access: ClickAccess = .missing) -> ClickSetup? {
        ClickSetup(access: access, version: OperatingSystemVersion(
            majorVersion: major, minorVersion: minor, patchVersion: 1
        ))
    }

    func testMissingAccessUsesTheInstalledSettingsPane() {
        XCTAssertEqual(guide(12, 7), .monterey)
        XCTAssertEqual(guide(13, 0), .accessibility)
        XCTAssertEqual(guide(26, 7), .accessibility)
        XCTAssertEqual(guide(27, 0), .deviceControl)
        XCTAssertEqual(guide(27, 2), .deviceControl)
        XCTAssertEqual(guide(27, 3), .protectionOverride)
        XCTAssertEqual(guide(27, 10), .protectionOverride)
        XCTAssertEqual(guide(28, 0), .protectionOverride)
    }

    func testExistingAccessDoesNotAskUsersToAddTheAppAgain() {
        XCTAssertEqual(guide(27, 3, .limited), .limited)
        XCTAssertNil(guide(12, 7, .full))
        XCTAssertNil(guide(26, 7, .full))
        XCTAssertNil(guide(27, 2, .full))
        XCTAssertNil(guide(27, 3, .full))
    }
}
