import LumaAutomation
import LumaCore
import LumaPersistence
import Foundation
import XCTest

final class WindowsAICompatibilityTests: XCTestCase {
    func testV332WindowsAISettingsProjectAndSurviveWorldAndTriggerEdits() throws {
        let source = try String(
            contentsOf: LegacyConfigurationTestSupport.fixtureURL("v332-ai-config.txt"),
            encoding: .utf8
        )
        var workspace = try LegacyConfigurationWorkspace(document: .init(source: source))

        XCTAssertEqual(workspace.projection.sourceVersion, 332)
        XCTAssertFalse(Mirror(reflecting: workspace.projection).children.contains { $0.label == "globalAI" })
        XCTAssertTrue(workspace.checkForUpdates)

        let world = try XCTUnwrap(workspace.servers.first)
        try workspace.updateServer(id: world.profile.id) {
            $0.profile.host = "changed.example:7777"
        }
        var trigger = try XCTUnwrap(workspace.globalTriggers.first)
        trigger.description = "Edited trigger"
        try workspace.updateTrigger(at: 0, in: .global, trigger: trigger)

        let saved = try workspace.renderedDocument()
        XCTAssertEqual(saved.value(at: ["Version"]), String(WindowsCompatibilityVersion.current))
        XCTAssertEqual(saved.value(at: ["AI", "Server"]), "localhost:11434")
        XCTAssertEqual(saved.value(at: ["AI", "Model"]), "llama3.2")
        XCTAssertEqual(
            saved.value(at: ["Connections", "Shortcuts", "LambdaMOO", "AIEndpoint"]),
            "https://legacy-ai.example.test/generate"
        )
        XCTAssertEqual(
            saved.value(at: ["Connections", "Shortcuts", "LambdaMOO", "AIModel"]),
            "legacy-world-model"
        )
        XCTAssertEqual(saved.value(at: ["CheckForUpdates"]), "true")
        XCTAssertEqual(saved.value(at: ["DockedCaptionFontName"]), "Segoe UI")
        XCTAssertEqual(saved.value(at: ["DockedCaptionHeight"]), "24")
        XCTAssertEqual(saved.value(at: ["FutureRoot"]), "preserve root extension")
        XCTAssertEqual(saved.value(at: ["Connections", "FutureConnections"]), "preserve connection extension")
        XCTAssertEqual(
            saved.value(at: ["Connections", "Shortcuts", "LambdaMOO", "FutureWorld"]),
            "preserve world extension"
        )
        XCTAssertEqual(
            saved.value(at: ["Connections", "Shortcuts", "LambdaMOO", "Characters", "Guest", "FutureCharacter"]),
            "preserve character extension"
        )
        XCTAssertTrue(saved.serialized().contains("FutureTrigger=\"preserve trigger extension\""))
        XCTAssertTrue(saved.serialized().contains("Description=\"Edited trigger\""))
    }

    func testNewConfigurationsAndExportsUseCurrentWindowsVersion() throws {
        var empty = try LegacyConfigurationWorkspace.empty()
        let freshWorldID = empty.addServer()
        let freshWorld = try XCTUnwrap(empty.servers.first { $0.profile.id == freshWorldID })
        let fresh = try empty.renderedDocument()
        XCTAssertEqual(fresh.value(at: ["Version"]), String(WindowsCompatibilityVersion.current))
        XCTAssertNil(fresh.value(at: ["AI", "Server"]))
        XCTAssertNil(fresh.value(at: ["AI", "Model"]))
        XCTAssertNil(fresh.value(at: ["Connections", "Shortcuts", freshWorld.profile.name, "AIEndpoint"]))
        XCTAssertNil(fresh.value(at: ["Connections", "Shortcuts", freshWorld.profile.name, "AIModel"]))

        let source = try String(
            contentsOf: LegacyConfigurationTestSupport.fixtureURL("v332-ai-config.txt"),
            encoding: .utf8
        )
        let workspace = try LegacyConfigurationWorkspace(document: .init(source: source))
        let world = try XCTUnwrap(workspace.servers.first)
        let profileExport = try workspace.exportProfileHierarchy(.world(world.profile.id))
        XCTAssertEqual(profileExport.value(at: ["Version"]), String(WindowsCompatibilityVersion.current))
        XCTAssertEqual(
            profileExport.value(at: ["Connections", "Shortcuts", "LambdaMOO", "AIEndpoint"]),
            "https://legacy-ai.example.test/generate"
        )
        XCTAssertEqual(
            profileExport.value(at: ["Connections", "Shortcuts", "LambdaMOO", "AIModel"]),
            "legacy-world-model"
        )

        let automationExport = try workspace.exportAutomation(
            kind: .triggers,
            selection: .item(.init(scope: .global, path: [0]))
        )
        XCTAssertEqual(automationExport.value(at: ["Version"]), String(WindowsCompatibilityVersion.current))
    }

    func testV332WorldHierarchyImportsWithoutDroppingWindowsFields() throws {
        let source = try String(
            contentsOf: LegacyConfigurationTestSupport.fixtureURL("v332-ai-config.txt"),
            encoding: .utf8
        )
        var destination = try LegacyConfigurationWorkspace.empty()
        _ = try destination.mergeProfileHierarchy(from: .init(source: source))

        let imported = try destination.renderedDocument()
        XCTAssertEqual(imported.value(at: ["Version"]), String(WindowsCompatibilityVersion.current))
        XCTAssertEqual(
            imported.value(at: ["Connections", "Shortcuts", "LambdaMOO", "FutureWorld"]),
            "preserve world extension"
        )
        XCTAssertEqual(
            imported.value(at: ["Connections", "Shortcuts", "LambdaMOO", "Characters", "Guest", "FutureCharacter"]),
            "preserve character extension"
        )
    }

}
