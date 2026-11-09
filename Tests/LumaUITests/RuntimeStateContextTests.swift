import Foundation
import XCTest
@testable import LumaUI

final class RuntimeStateContextTests: XCTestCase {
    func testReleaseAndDebugUseSeparateConfigurationRoots() {
        let support = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }

        let release = RuntimeStateContext.resolve(
            bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )
        let debug = RuntimeStateContext.resolve(
            bundleIdentifier: RuntimeStateContext.debugBundleIdentifier,
            applicationSupportDirectory: support
        )

        XCTAssertEqual(release.configuration, .release)
        XCTAssertEqual(debug.configuration, .debug)
        XCTAssertEqual(release.configurationDirectory.lastPathComponent, "LumaMU")
        XCTAssertEqual(debug.configurationDirectory.lastPathComponent, "LumaMU-Debug")
        XCTAssertNotEqual(release.configurationDirectory, debug.configurationDirectory)
        XCTAssertNil(release.defaultsSuiteName)
        XCTAssertNil(debug.defaultsSuiteName)
    }

    func testUIOverridesAreAcceptedOnlyInUITestingMode() {
        let support = temporaryDirectory()
        let stateDirectory = support.appendingPathComponent("run-state", isDirectory: true)
        let suiteName = "RuntimeStateContextTests.\(UUID().uuidString)"
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: support)
        }

        let overrides = [
            "LUMAMU_UI_TEST_STATE_DIRECTORY": stateDirectory.path,
            "LUMAMU_UI_TEST_DEFAULTS_SUITE": suiteName,
        ]
        let release = RuntimeStateContext.resolve(
            environment: overrides,
            bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )
        XCTAssertFalse(release.isUITesting)
        XCTAssertEqual(release.configuration, .release)
        XCTAssertEqual(release.configurationDirectory.lastPathComponent, "LumaMU")
        XCTAssertNil(release.defaultsSuiteName)

        var uiEnvironment = overrides
        uiEnvironment["LUMAMU_UI_TESTING"] = "1"
        let ui = RuntimeStateContext.resolve(
            environment: uiEnvironment,
            bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )
        XCTAssertTrue(ui.isUITesting)
        XCTAssertEqual(ui.configuration, .uiTest)
        XCTAssertEqual(ui.configurationDirectory, stateDirectory.standardizedFileURL)
        XCTAssertEqual(ui.defaultsSuiteName, suiteName)
        XCTAssertNotEqual(ui.configurationDirectory, release.releaseConfigurationDirectory)
    }

    func testUIOverrideCannotSelectReleaseDirectory() {
        let support = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let releaseDirectory = support.appendingPathComponent("LumaMU", isDirectory: true)
        let context = RuntimeStateContext.resolve(
            environment: [
                "LUMAMU_UI_TESTING": "1",
                "LUMAMU_UI_TEST_STATE_DIRECTORY": releaseDirectory.path,
            ],
            bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )

        XCTAssertTrue(context.isUITesting)
        XCTAssertNotEqual(context.configurationDirectory, releaseDirectory.standardizedFileURL)
        XCTAssertNotEqual(context.configurationDirectory, context.releaseConfigurationDirectory)
    }

    @MainActor
    func testPersistenceWritesStayInsideDebugAndUITestRoots() throws {
        let support = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }

        let debug = RuntimeStateContext.resolve(
            bundleIdentifier: RuntimeStateContext.debugBundleIdentifier,
            applicationSupportDirectory: support
        )
        let debugLibrary = try ProfileLibrary(storageDirectory: debug.configurationDirectory)
        try debugLibrary.mutate { _ in }

        XCTAssertTrue(FileManager.default.fileExists(
            atPath: debug.configurationDirectory.appendingPathComponent("Config.txt").path
        ))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: debug.releaseConfigurationDirectory.appendingPathComponent("Config.txt").path
        ))

        let uiDirectory = support.appendingPathComponent("ui-state", isDirectory: true)
        let ui = RuntimeStateContext.resolve(
            environment: [
                "LUMAMU_UI_TESTING": "1",
                "LUMAMU_UI_TEST_STATE_DIRECTORY": uiDirectory.path,
                "LUMAMU_UI_TEST_DEFAULTS_SUITE": "RuntimeStateContextTests.\(UUID().uuidString)",
            ],
            bundleIdentifier: RuntimeStateContext.debugBundleIdentifier,
            applicationSupportDirectory: support
        )
        let uiLibrary = try ProfileLibrary(storageDirectory: ui.configurationDirectory)
        try uiLibrary.mutate { _ in }

        XCTAssertTrue(FileManager.default.fileExists(
            atPath: ui.configurationDirectory.appendingPathComponent("Config.txt").path
        ))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: ui.releaseConfigurationDirectory.appendingPathComponent("Config.txt").path
        ))
    }

    func testResetClearsAllImplicitUITestState() throws {
        let support = temporaryDirectory()
        let suiteName = "RuntimeStateContextTests.\(UUID().uuidString)"
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: support)
        }
        let context = RuntimeStateContext.resolve(
            environment: [
                "LUMAMU_UI_TESTING": "1",
                "LUMAMU_UI_TEST_STATE_DIRECTORY": support.appendingPathComponent("state").path,
                "LUMAMU_UI_TEST_DEFAULTS_SUITE": suiteName,
            ],
            bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )
        try FileManager.default.createDirectory(
            at: context.configurationDirectory,
            withIntermediateDirectories: true
        )
        for name in ["Config.txt", "Config.backup.txt", "Config.mac.json", "Recovery.dat"] {
            try Data("state".utf8).write(
                to: context.configurationDirectory.appendingPathComponent(name)
            )
        }
        context.defaults.set("saved", forKey: "RuntimeStateContextTests.key")

        try context.resetUITestState()

        XCTAssertTrue(FileManager.default.fileExists(atPath: context.configurationDirectory.path))
        for name in ["Config.txt", "Config.backup.txt", "Config.mac.json", "Recovery.dat"] {
            XCTAssertFalse(FileManager.default.fileExists(
                atPath: context.configurationDirectory.appendingPathComponent(name).path
            ))
        }
        XCTAssertNil(context.defaults.object(forKey: "RuntimeStateContextTests.key"))
    }

    @MainActor
    func testClearActivePreferencesDomainRemovesWorkspaceAndFrameStateOnly() {
        let support = temporaryDirectory()
        let suiteName = "RuntimeStateContextTests.\(UUID().uuidString)"
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: support)
        }

        let context = RuntimeStateContext.resolve(
            environment: [
                "LUMAMU_UI_TESTING": "1",
                "LUMAMU_UI_TEST_STATE_DIRECTORY": support.appendingPathComponent("state").path,
                "LUMAMU_UI_TEST_DEFAULTS_SUITE": suiteName,
            ],
            bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )
        context.defaults.set("workspace", forKey: "LumaMU.WorkspacePreferences.v1")
        context.defaults.set("frame", forKey: "NSWindow Frame LumaMUClientWindow")
        context.defaults.set("other", forKey: "RuntimeStateContextTests.other")

        context.clearActivePreferencesDomain()

        XCTAssertNil(context.defaults.object(forKey: "LumaMU.WorkspacePreferences.v1"))
        XCTAssertNil(context.defaults.object(forKey: "NSWindow Frame LumaMUClientWindow"))
        XCTAssertNil(context.defaults.object(forKey: "RuntimeStateContextTests.other"))
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("LumaMU.RuntimeStateContextTests.\(UUID().uuidString)", isDirectory: true)
    }
}
