import Foundation
import XCTest
@testable import LumaUI

final class LegacySettingsMigrationTests: XCTestCase {
    func testAbsentLegacyDataIsRecordedAndNotImportedOnALaterLaunch() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let domains = domains()
        defer { clearDomains(domains) }
        let context = context(support: support)

        try migrate(context, domains)
        XCTAssertTrue(FileManager.default.fileExists(atPath: marker(in: support, debug: false).path))

        let legacyFile = support.appendingPathComponent("BeipMU/Config.txt")
        try FileManager.default.createDirectory(at: legacyFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("late legacy data".utf8).write(to: legacyFile)
        try migrate(context, domains)

        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("LumaMU").path))
    }

    func testCompleteLegacyTreeAndPreferencesAreCopiedAndTranslated() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let domains = domains()
        defer { clearDomains(domains) }
        let legacyRoot = support.appendingPathComponent("BeipMU", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyRoot, withIntermediateDirectories: true)
        let expectedFiles = [
            "Config.txt": "configuration",
            "Config.txt.bak": "backup",
            "Config.txt.lock": "sidecar",
            "Recovery.dat": "recovery",
            "state/recovery.pending": "recovery sidecar",
        ]
        for (path, contents) in expectedFiles {
            let file = legacyRoot.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(contents.utf8).write(to: file)
        }
        let externalFileReference = "/Users/example/MUD/Logs/world.log"
        UserDefaults.standard.setPersistentDomain([
            "BeipMU.WorkspacePreferences.v1": Data("legacy preferences".utf8),
            "NSWindow Frame BeipMUClientWindow": "saved frame",
            "recentExternalLog": externalFileReference,
        ], forName: domains.old)
        let context = context(support: support)

        try migrate(context, domains)

        let newRoot = support.appendingPathComponent("LumaMU", isDirectory: true)
        for (path, contents) in expectedFiles {
            XCTAssertEqual(try String(contentsOf: newRoot.appendingPathComponent(path), encoding: .utf8), contents)
        }
        let migratedPreferences = try XCTUnwrap(UserDefaults.standard.persistentDomain(forName: domains.new))
        XCTAssertEqual(migratedPreferences["LumaMU.WorkspacePreferences.v1"] as? Data, Data("legacy preferences".utf8))
        XCTAssertEqual(migratedPreferences["NSWindow Frame LumaMUClientWindow"] as? String, "saved frame")
        XCTAssertEqual(migratedPreferences["recentExternalLog"] as? String, externalFileReference)
        XCTAssertNotNil(UserDefaults.standard.persistentDomain(forName: domains.old)?["BeipMU.WorkspacePreferences.v1"])
    }

    func testMigrationUsesRunningProcessPreferencesDomainAndRestoresItsContents() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let sourceDomain = domains().old
        defer { UserDefaults.standard.removePersistentDomain(forName: sourceDomain) }
        let processDomain = try XCTUnwrap(Bundle.main.bundleIdentifier)
        let context = RuntimeStateContext.resolve(
            bundleIdentifier: processDomain,
            applicationSupportDirectory: support
        )
        XCTAssertEqual(context.defaultsDomainName, processDomain)

        let originalProcessDomain = UserDefaults.standard.persistentDomain(forName: processDomain)
        var restoredProcessDomain = false
        func restoreProcessDomain() {
            if let originalProcessDomain {
                UserDefaults.standard.setPersistentDomain(originalProcessDomain, forName: processDomain)
            } else {
                UserDefaults.standard.removePersistentDomain(forName: processDomain)
            }
            restoredProcessDomain = true
        }
        defer {
            if !restoredProcessDomain {
                restoreProcessDomain()
            }
        }

        UserDefaults.standard.setPersistentDomain([
            "LumaMU.conflictingPreference": "current process value",
            "processOnlyPreference": "keep me",
        ], forName: processDomain)
        UserDefaults.standard.setPersistentDomain([
            "BeipMU.conflictingPreference": "legacy value",
            "BeipMU.migratedPreference": "legacy-only value",
        ], forName: sourceDomain)

        try LegacySettingsMigration.migrate(context: context, legacyDomainName: sourceDomain)

        let migratedProcessDomain = try XCTUnwrap(UserDefaults.standard.persistentDomain(forName: processDomain))
        XCTAssertEqual(migratedProcessDomain["LumaMU.conflictingPreference"] as? String, "current process value")
        XCTAssertEqual(migratedProcessDomain["LumaMU.migratedPreference"] as? String, "legacy-only value")
        XCTAssertEqual(migratedProcessDomain["processOnlyPreference"] as? String, "keep me")
        XCTAssertEqual(
            UserDefaults.standard.persistentDomain(forName: sourceDomain)?["BeipMU.migratedPreference"] as? String,
            "legacy-only value"
        )

        restoreProcessDomain()
        XCTAssertTrue(
            NSDictionary(dictionary: UserDefaults.standard.persistentDomain(forName: processDomain) ?? [:])
                .isEqual(to: originalProcessDomain ?? [:])
        )
    }

    func testExistingLumaConfigurationAndPreferenceValuesWin() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let domains = domains()
        defer { clearDomains(domains) }
        let legacyRoot = support.appendingPathComponent("BeipMU", isDirectory: true)
        let newRoot = support.appendingPathComponent("LumaMU", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: newRoot, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: legacyRoot.appendingPathComponent("Config.txt"))
        try Data("new".utf8).write(to: newRoot.appendingPathComponent("Config.txt"))
        UserDefaults.standard.setPersistentDomain([
            "BeipMU.WorkspacePreferences.v1": Data("legacy".utf8),
            "BeipMU.onlyLegacy": "copied",
        ], forName: domains.old)
        UserDefaults.standard.setPersistentDomain([
            "LumaMU.WorkspacePreferences.v1": Data("destination".utf8),
        ], forName: domains.new)
        let context = context(support: support)

        try migrate(context, domains)

        XCTAssertEqual(try String(contentsOf: newRoot.appendingPathComponent("Config.txt"), encoding: .utf8), "new")
        XCTAssertFalse(FileManager.default.fileExists(atPath: newRoot.appendingPathComponent("onlyLegacy").path))
        let migratedPreferences = try XCTUnwrap(UserDefaults.standard.persistentDomain(forName: domains.new))
        XCTAssertEqual(migratedPreferences["LumaMU.WorkspacePreferences.v1"] as? Data, Data("destination".utf8))
        XCTAssertEqual(migratedPreferences["LumaMU.onlyLegacy"] as? String, "copied")
    }

    func testCopyFailureLeavesNoCommitAndCanBeRetried() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let domains = domains()
        defer { clearDomains(domains) }
        let legacyRoot = support.appendingPathComponent("BeipMU", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyRoot, withIntermediateDirectories: true)
        try Data("legacy".utf8).write(to: legacyRoot.appendingPathComponent("Config.txt"))
        let context = context(support: support)

        XCTAssertThrowsError(try migrate(context, domains, fileManager: FailingCopyFileManager()))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("LumaMU").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker(in: support, debug: false).path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: support.path).filter { $0.hasPrefix(".LumaMU-migration-stage-") }, [])

        try migrate(context, domains)
        XCTAssertEqual(try String(contentsOf: support.appendingPathComponent("LumaMU/Config.txt"), encoding: .utf8), "legacy")
        XCTAssertTrue(FileManager.default.fileExists(atPath: marker(in: support, debug: false).path))
    }

    func testReleaseAndDebugMigrationsUseIndependentRootsAndMarkers() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let domains = domains()
        defer { clearDomains(domains) }
        for (name, contents) in [("BeipMU", "release"), ("BeipMU-Debug", "debug")] {
            let root = support.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            try Data(contents.utf8).write(to: root.appendingPathComponent("Config.txt"))
        }

        try migrate(context(support: support), domains)
        XCTAssertTrue(FileManager.default.fileExists(atPath: marker(in: support, debug: false).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker(in: support, debug: true).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("LumaMU/Config.txt").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("LumaMU-Debug/Config.txt").path))

        try migrate(context(support: support, debug: true), domains)
        XCTAssertEqual(try String(contentsOf: support.appendingPathComponent("LumaMU-Debug/Config.txt"), encoding: .utf8), "debug")
        XCTAssertTrue(FileManager.default.fileExists(atPath: marker(in: support, debug: true).path))
    }

    func testUITestLaunchSkipsMigrationAndRejectsBothProductionRoots() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let legacyRoot = support.appendingPathComponent("BeipMU", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyRoot, withIntermediateDirectories: true)
        try Data("legacy".utf8).write(to: legacyRoot.appendingPathComponent("Config.txt"))
        let protectedRoots = ["BeipMU", "BeipMU-Debug", "LumaMU", "LumaMU-Debug"]
            .map { support.appendingPathComponent($0, isDirectory: true).standardizedFileURL }

        for protected in protectedRoots {
            let environment = [RuntimeStateContext.uiTestingKey: "1", RuntimeStateContext.uiTestStateDirectoryKey: protected.path]
            let context = RuntimeStateContext.resolve(
                environment: environment,
                bundleIdentifier: RuntimeStateContext.releaseBundleIdentifier,
                applicationSupportDirectory: support
            )
            XCTAssertTrue(context.isUITesting)
            XCTAssertFalse(protected == context.configurationDirectory)
            XCTAssertFalse(protected.isAncestor(of: context.configurationDirectory))
            try LegacySettingsMigration.migrate(context: context)
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("LumaMU").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker(in: support, debug: false).path))
    }

    func testMigrationMarkerSurvivesResetOfTheLumaConfigurationRoot() throws {
        let support = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: support) }
        let domains = domains()
        defer { clearDomains(domains) }
        let legacyRoot = support.appendingPathComponent("BeipMU", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyRoot, withIntermediateDirectories: true)
        try Data("legacy".utf8).write(to: legacyRoot.appendingPathComponent("Config.txt"))
        let context = context(support: support)

        try migrate(context, domains)
        try FileManager.default.removeItem(at: support.appendingPathComponent("LumaMU"))
        try migrate(context, domains)

        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("LumaMU").path))
        XCTAssertEqual(try String(contentsOf: legacyRoot.appendingPathComponent("Config.txt"), encoding: .utf8), "legacy")
        XCTAssertTrue(FileManager.default.fileExists(atPath: marker(in: support, debug: false).path))
    }

    private func context(support: URL, debug: Bool = false) -> RuntimeStateContext {
        RuntimeStateContext.resolve(
            bundleIdentifier: debug ? RuntimeStateContext.debugBundleIdentifier : RuntimeStateContext.releaseBundleIdentifier,
            applicationSupportDirectory: support
        )
    }

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("LumaMU-Migration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func domains() -> (old: String, new: String) {
        let suffix = UUID().uuidString
        return ("org.beipmu.MigrationTests.\(suffix)", "org.lumamu.MigrationTests.\(suffix)")
    }

    private func clearDomains(_ domains: (old: String, new: String)) {
        UserDefaults.standard.removePersistentDomain(forName: domains.old)
        UserDefaults.standard.removePersistentDomain(forName: domains.new)
    }

    private func migrate(
        _ context: RuntimeStateContext,
        _ domains: (old: String, new: String),
        fileManager: FileManager = .default
    ) throws {
        try LegacySettingsMigration.migrate(
            context: context,
            fileManager: fileManager,
            legacyDomainName: domains.old,
            destinationDomainName: domains.new
        )
    }

    private func marker(in support: URL, debug: Bool) -> URL {
        support.appendingPathComponent(".LumaMU-settings-migration-\(debug ? "debug" : "release")-v1")
    }
}

private final class FailingCopyFileManager: FileManager {
    override func copyItem(at srcURL: URL, to dstURL: URL) throws {
        throw NSError(domain: "LegacySettingsMigrationTests", code: 1)
    }
}

private extension URL {
    func isAncestor(of other: URL) -> Bool {
        other.standardizedFileURL.path.hasPrefix(standardizedFileURL.path + "/")
    }
}
