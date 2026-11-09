import AppKit
import LumaPersistence
import XCTest
@testable import LumaUI

final class ApplicationDelegateTests: XCTestCase {
    @MainActor
    func testConfigurationImportedAlertDescribesSelectedFile() throws {
        let url = URL(fileURLWithPath: "/tmp/Config-import.txt")

        let alert = ApplicationDelegate.configurationImportedAlert(for: url)

        XCTAssertEqual(alert.alertStyle, .informational)
        XCTAssertTrue(alert.informativeText.contains("Config-import.txt"))
        XCTAssertEqual(alert.buttons.map(\.title), ["OK"])
    }

    @MainActor
    func testNewerConfigurationWarningNamesVersionsAndDefaultsToCancelAction() {
        let version = LegacyConfigurationVersion.currentWindows + 1
        let alert = ApplicationDelegate.newerConfigurationImportAlert(
            version: version,
            fileName: "FutureConfig.txt"
        )

        XCTAssertTrue(alert.informativeText.contains("FutureConfig.txt"))
        XCTAssertTrue(alert.informativeText.contains("version \(version)"))
        XCTAssertTrue(alert.informativeText.contains("version \(LegacyConfigurationVersion.currentWindows)"))
        XCTAssertEqual(alert.alertStyle, .warning)
        XCTAssertEqual(alert.buttons.first?.title, "Cancel")
        XCTAssertEqual(alert.buttons.last?.title, "Import Anyway")
    }

    @MainActor
    func testUpdateAvailableAlertShowsVersionAndReleaseAction() {
        let release = AvailableGitHubRelease(
            version: "0.5",
            url: URL(string: "https://github.com/evokaz/LumaMU/releases/tag/v0.5")!
        )

        let alert = ApplicationDelegate.updateAvailableAlert(for: release, currentVersion: "0.4")

        XCTAssertTrue(alert.informativeText.contains("0.5"))
        XCTAssertTrue(alert.informativeText.contains("0.4"))
        XCTAssertEqual(alert.buttons.first?.title, "Open Release Page")
        XCTAssertEqual(alert.buttons.last?.title, "Later")
    }

    @MainActor
    func testManualUpdateCheckAlertsReportCurrentOrFailure() throws {
        let currentAlert = try XCTUnwrap(
            ApplicationDelegate.manualUpdateCheckAlert(for: .upToDate, currentVersion: "0.4")
        )
        XCTAssertEqual(currentAlert.alertStyle, .informational)
        XCTAssertTrue(currentAlert.informativeText.contains("0.4"))
        XCTAssertEqual(currentAlert.buttons.map(\.title), ["OK"])

        let failedAlert = try XCTUnwrap(
            ApplicationDelegate.manualUpdateCheckAlert(for: .failed, currentVersion: "0.4")
        )
        XCTAssertEqual(failedAlert.alertStyle, .warning)
        XCTAssertFalse(failedAlert.informativeText.isEmpty)
        XCTAssertEqual(failedAlert.buttons.map(\.title), ["OK"])
    }
}
