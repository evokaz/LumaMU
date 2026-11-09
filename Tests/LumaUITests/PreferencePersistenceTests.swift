import LumaPersistence
import AppKit
import LumaCore
@testable import LumaUI
import Foundation
import XCTest

final class PreferencePersistenceTests: XCTestCase {
    func testNewPreferencesUseClassicGrayOnlyForOrdinaryOutput() {
        let preferences = WorkspacePreferences()

        XCTAssertEqual(preferences.globalTextWindowSettings.foregroundHex, "#C0C0C0")
        XCTAssertEqual(preferences.theme.foregroundHex, "#E6E6E6")
        XCTAssertEqual(preferences.globalInputWindowSettings.foregroundHex, "#E6E6E6")
    }

    func testWorkspacePreferencesRoundTrip() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let preferences = WorkspacePreferences(
            outputHistoryLimit: 2_000,
            showsTimestamps: true,
            usesFanFoldBackgrounds: true,
            outputSplit: true,
            showsInlineImagePreviews: true,
            stickyInput: true,
            inputPrefix: "say ",
            inputHeight: 142,
            checksSpelling: false,
            speechVoiceIdentifier: "com.apple.voice.compact.en-US.Samantha",
            theme: .init(mode: .custom, foregroundHex: "#112233", backgroundHex: "#445566", accentHex: "#778899"),
            logging: .init(logsSentText: true, logsTypedText: true, includesTime: true, wrapWidth: 100),
            dockPlacement: .floating,
            lastDockedPlacement: .left,
            dockThickness: 333,
            workspaceLayout: .splitSidebars,
            workspaceLayouts: ["world/character": .stackedBottom],
            characterNotes: ["example": "Remember the hidden door."],
            spawnSurfaces: [
                "world/character": .init(
                    standaloneWindows: ["WHO"],
                    tabGroups: [.init(title: "Channels", tabs: ["Public", "Staff"], selectedTab: "Staff")]
                ),
            ],
            atlasSurfaces: [
                "world/character": .init(
                    filePath: "/tmp/map.atlas", mapIndex: 2,
                    currentMapIndex: 1, currentRoomIndex: 4,
                    scale: 1.75, originX: 120, originY: -30,
                    selectionFilterRaw: AtlasSelectionFilter.rooms.rawValue,
                    liveTracking: true
                ),
            ],
            webViewPanes: [
                "world/character": [try XCTUnwrap(SavedWebViewPane(.init(
                    id: "status",
                    url: try XCTUnwrap(URL(string: "https://example.invalid/status")),
                    dock: .right,
                    width: 480,
                    height: 320
                )))],
            ],
            tileMapEdits: [
                "world/character": ["surface": .init(name: "surface", columns: 2, rows: 1, encoding: .hex8, tiles: [3, 4])],
            ],
        )
        WorkspacePreferencesStore.save(preferences, defaults: defaults)
        XCTAssertEqual(WorkspacePreferencesStore.load(defaults: defaults), preferences)
        let savedJSON = try XCTUnwrap(defaults.data(forKey: "LumaMU.WorkspacePreferences.v1"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: savedJSON) as? [String: Any])
        XCTAssertNil(object["menuStripPosition"])
    }

    func testWorkspacePreferencesUseSafeDefaultsForMissingOrCorruptData() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }
        XCTAssertEqual(WorkspacePreferencesStore.load(defaults: defaults), .init())
        defaults.set(Data("not json".utf8), forKey: "LumaMU.WorkspacePreferences.v1")
        XCTAssertEqual(WorkspacePreferencesStore.load(defaults: defaults), .init())
    }

    func testWorkspacePreferencesResetClearsSavedWorkspaceState() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }

        WorkspacePreferencesStore.save(
            .init(
                workspaceLayouts: ["world": .mainOnly.inserting(.spawn("Pages"), side: .right)],
                spawnSurfaces: ["world": .init(standaloneWindows: ["Pages"])]
            ),
            defaults: defaults
        )
        WorkspacePreferencesStore.reset(defaults: defaults)

        XCTAssertEqual(WorkspacePreferencesStore.load(defaults: defaults), .init())
    }

    func testSessionPreferenceWritesDoNotEraseOtherSessionsSpawnState() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }
        var first = WorkspacePreferences()
        var second = WorkspacePreferences()
        first.spawnSurfaces["world/first"] = .init(standaloneWindows: ["Pages"])
        first.workspaceLayouts["world/first"] = .mainOnly.inserting(.spawn("Pages"), side: .right)
        second.spawnSurfaces["world/second"] = .init(standaloneWindows: ["WHO"])
        second.workspaceLayouts["world/second"] = .mainOnly

        _ = WorkspacePreferencesStore.saveMergingSessionState(
            first,
            sessionKey: "world/first",
            defaults: defaults
        )
        _ = WorkspacePreferencesStore.saveMergingSessionState(
            second,
            sessionKey: "world/second",
            defaults: defaults
        )

        let restored = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(restored.spawnSurfaces["world/first"]?.standaloneWindows, ["Pages"])
        XCTAssertEqual(restored.spawnSurfaces["world/second"]?.standaloneWindows, ["WHO"])
        XCTAssertTrue(restored.workspaceLayouts["world/first"]?.panes.contains(.spawn("Pages")) == true)
    }

    func testOlderPreferencesDecodeWithoutWorkspaceLayoutFields() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let legacy = #"{"outputHistoryLimit":3000,"showsTimestamps":true,"usesFanFoldBackgrounds":false,"stickyInput":true,"inputPrefix":"pose ","checksSpelling":false}"#
        defaults.set(Data(legacy.utf8), forKey: "LumaMU.WorkspacePreferences.v1")
        let decoded = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(decoded.outputHistoryLimit, 3_000)
        XCTAssertTrue(decoded.showsTimestamps)
        XCTAssertEqual(decoded.inputPrefix, "pose ")
        XCTAssertEqual(decoded.inputHeight, 64)
        XCTAssertEqual(decoded.dockPlacement, .hidden)
        XCTAssertEqual(decoded.lastDockedPlacement, .right)
        XCTAssertFalse(decoded.outputSplit)
        XCTAssertFalse(decoded.showsInlineImagePreviews)
        XCTAssertNil(decoded.workspaceLayout)
        XCTAssertEqual(decoded.characterNotes, [:])
        XCTAssertEqual(decoded.spawnSurfaces, [:])
        XCTAssertEqual(decoded.atlasSurfaces, [:])
        XCTAssertEqual(decoded.workspaceLayouts, [:])
        XCTAssertEqual(decoded.webViewPanes, [:])
        XCTAssertEqual(decoded.tileMapEdits, [:])
    }

    func testLegacyOutputForegroundMigratesAtEveryScopeAndPersistsTheSchemaMarker() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let identity = TextWindowSettingsIdentity(world: "World", character: "Character", tab: "Main")
        var legacy = WorkspacePreferences(
            theme: .init(foregroundHex: "#E6E6E6"),
            globalInputWindowSettings: .init(foregroundHex: "#E6E6E6")
        )
        legacy.globalTextWindowSettings.foregroundHex = "#E6E6E6"
        legacy.worldTextWindowSettings[try XCTUnwrap(identity.worldKey)] = .init(
            usesGlobalSettings: false,
            settings: .init(foregroundHex: "#E6E6E6")
        )
        legacy.worldTextWindowSettings["custom-world"] = .init(
            usesGlobalSettings: false,
            settings: .init(foregroundHex: "#112233")
        )
        legacy.characterTextWindowSettings[try XCTUnwrap(identity.characterKey)] = .init(
            usesGlobalSettings: true,
            settings: .init(foregroundHex: "#E6E6E6")
        )
        legacy.characterTextWindowSettings["custom-character"] = .init(
            usesGlobalSettings: false,
            settings: .init(foregroundHex: "#223344")
        )
        legacy.tabTextWindowSettings[try XCTUnwrap(identity.tabKey)] = .init(
            usesGlobalSettings: false,
            settings: .init(foregroundHex: "#E6E6E6")
        )
        legacy.tabTextWindowSettings["custom-tab"] = .init(
            usesGlobalSettings: false,
            settings: .init(foregroundHex: "#334455")
        )

        var object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(legacy)) as? [String: Any]
        )
        object.removeValue(forKey: "schemaVersion")
        defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "LumaMU.WorkspacePreferences.v1")

        let migrated = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(migrated.schemaVersion, WorkspacePreferences.currentSchemaVersion)
        XCTAssertEqual(migrated.globalTextWindowSettings.foregroundHex, "#C0C0C0")
        XCTAssertEqual(migrated.worldTextWindowSettings[try XCTUnwrap(identity.worldKey)]?.settings.foregroundHex, "#C0C0C0")
        XCTAssertEqual(migrated.characterTextWindowSettings[try XCTUnwrap(identity.characterKey)]?.settings.foregroundHex, "#C0C0C0")
        XCTAssertEqual(migrated.tabTextWindowSettings[try XCTUnwrap(identity.tabKey)]?.settings.foregroundHex, "#C0C0C0")
        XCTAssertEqual(migrated.worldTextWindowSettings["custom-world"]?.settings.foregroundHex, "#112233")
        XCTAssertEqual(migrated.characterTextWindowSettings["custom-character"]?.settings.foregroundHex, "#223344")
        XCTAssertEqual(migrated.tabTextWindowSettings["custom-tab"]?.settings.foregroundHex, "#334455")
        XCTAssertTrue(migrated.characterTextWindowSettings[try XCTUnwrap(identity.characterKey)]?.usesGlobalSettings == true)
        XCTAssertEqual(migrated.theme.foregroundHex, "#E6E6E6")
        XCTAssertEqual(migrated.globalInputWindowSettings.foregroundHex, "#E6E6E6")

        let saved = try XCTUnwrap(
            JSONSerialization.jsonObject(with: try XCTUnwrap(defaults.data(forKey: "LumaMU.WorkspacePreferences.v1"))) as? [String: Any]
        )
        XCTAssertEqual(saved["schemaVersion"] as? Int, WorkspacePreferences.currentSchemaVersion)

        _ = WorkspacePreferencesStore.update(defaults: defaults) { preferences in
            preferences.globalTextWindowSettings.foregroundHex = "#E6E6E6"
        }
        XCTAssertEqual(WorkspacePreferencesStore.load(defaults: defaults).globalTextWindowSettings.foregroundHex, "#E6E6E6")
    }

    func testRetiredMenuStripFieldCanBeReadAndConsumedWithoutASecondSourceOfTruth() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let data = try JSONSerialization.data(withJSONObject: [
            "menuStripPosition": "bottom",
            "outputHistoryLimit": 2_000,
        ])
        defaults.set(data, forKey: "LumaMU.WorkspacePreferences.v1")
        XCTAssertTrue(WorkspacePreferencesStore.hasLegacyMenuStripPosition(defaults: defaults))
        XCTAssertEqual(WorkspacePreferencesStore.legacyMenuStripPosition(defaults: defaults), .bottom)
        XCTAssertTrue(WorkspacePreferencesStore.consumeLegacyMenuStripPosition(defaults: defaults))
        XCTAssertFalse(WorkspacePreferencesStore.hasLegacyMenuStripPosition(defaults: defaults))
        XCTAssertEqual(WorkspacePreferencesStore.load(defaults: defaults).outputHistoryLimit, 2_000)
    }

    func testUnsafeLayoutValuesAreNormalizedOnLoad() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }
        WorkspacePreferencesStore.save(.init(
            outputHistoryLimit: 1,
            inputHeight: 5_000,
            lastDockedPlacement: .floating,
            dockThickness: 5_000,
            workspaceLayout: .split(
                axis: .columns,
                fraction: 20,
                first: .pane(.main),
                second: .pane(.notes)
            )
        ), defaults: defaults)
        let decoded = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(decoded.outputHistoryLimit, 100)
        XCTAssertEqual(decoded.inputHeight, 1_000)
        XCTAssertEqual(decoded.lastDockedPlacement, .right)
        XCTAssertEqual(decoded.dockThickness, 600)
        guard case let .split(_, fraction, _, _) = decoded.workspaceLayout else {
            return XCTFail("Expected saved split layout")
        }
        XCTAssertEqual(fraction, 0.85)
    }

    func testWindowSettingsNormalizeAcrossEveryScopeAndPreserveOverrides() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let identity = TextWindowSettingsIdentity(world: "World", character: "Character", tab: "Main")
        var preferences = WorkspacePreferences(inputHeight: 5, dockThickness: 900)
        preferences.globalTextWindowSettings.fontSize = 2
        preferences.globalInputWindowSettings.fontSize = 120
        preferences.worldTextWindowSettings[try XCTUnwrap(identity.worldKey)] = .init(
            usesGlobalSettings: false,
            settings: .init(fontSize: 120)
        )
        preferences.worldTextWindowSettings["sibling-world"] = .init(
            usesGlobalSettings: true,
            settings: .init(fontSize: 23)
        )
        preferences.worldInputWindowSettings[try XCTUnwrap(identity.worldKey)] = .init(
            usesGlobalSettings: true,
            settings: .init(fontSize: 2)
        )
        preferences.worldInputWindowSettings["sibling-world"] = .init(
            usesGlobalSettings: false,
            settings: .init(fontSize: 24)
        )
        preferences.characterTextWindowSettings[try XCTUnwrap(identity.characterKey)] = .init(
            usesGlobalSettings: true,
            settings: .init(fontSize: 2)
        )
        preferences.characterInputWindowSettings[try XCTUnwrap(identity.characterKey)] = .init(
            usesGlobalSettings: false,
            settings: .init(fontSize: 120)
        )
        preferences.tabTextWindowSettings[try XCTUnwrap(identity.tabKey)] = .init(
            usesGlobalSettings: false,
            settings: .init(fontSize: 120)
        )
        preferences.tabInputWindowSettings[try XCTUnwrap(identity.tabKey)] = .init(
            usesGlobalSettings: true,
            settings: .init(fontSize: 2)
        )
        WorkspacePreferencesStore.save(preferences, defaults: defaults)

        let normalized = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(normalized.inputHeight, 30)
        XCTAssertEqual(normalized.dockThickness, 600)
        XCTAssertEqual(normalized.globalTextWindowSettings.fontSize, 6)
        XCTAssertEqual(normalized.globalInputWindowSettings.fontSize, 96)
        XCTAssertEqual(normalized.worldTextWindowSettings[try XCTUnwrap(identity.worldKey)]?.settings.fontSize, 96)
        XCTAssertEqual(normalized.worldTextWindowSettings["sibling-world"]?.settings.fontSize, 23)
        XCTAssertEqual(normalized.worldInputWindowSettings[try XCTUnwrap(identity.worldKey)]?.settings.fontSize, 6)
        XCTAssertEqual(normalized.worldInputWindowSettings["sibling-world"]?.settings.fontSize, 24)
        XCTAssertEqual(normalized.characterTextWindowSettings[try XCTUnwrap(identity.characterKey)]?.settings.fontSize, 6)
        XCTAssertEqual(normalized.characterInputWindowSettings[try XCTUnwrap(identity.characterKey)]?.settings.fontSize, 96)
        XCTAssertEqual(normalized.tabTextWindowSettings[try XCTUnwrap(identity.tabKey)]?.settings.fontSize, 96)
        XCTAssertEqual(normalized.tabInputWindowSettings[try XCTUnwrap(identity.tabKey)]?.settings.fontSize, 6)
        XCTAssertFalse(normalized.worldTextWindowSettings[try XCTUnwrap(identity.worldKey)]!.usesGlobalSettings)
        XCTAssertTrue(normalized.worldTextWindowSettings["sibling-world"]!.usesGlobalSettings)
        XCTAssertTrue(normalized.worldInputWindowSettings[try XCTUnwrap(identity.worldKey)]!.usesGlobalSettings)
        XCTAssertFalse(normalized.worldInputWindowSettings["sibling-world"]!.usesGlobalSettings)
        XCTAssertTrue(normalized.characterTextWindowSettings[try XCTUnwrap(identity.characterKey)]!.usesGlobalSettings)
        XCTAssertFalse(normalized.characterInputWindowSettings[try XCTUnwrap(identity.characterKey)]!.usesGlobalSettings)
        XCTAssertFalse(normalized.tabTextWindowSettings[try XCTUnwrap(identity.tabKey)]!.usesGlobalSettings)
        XCTAssertTrue(normalized.tabInputWindowSettings[try XCTUnwrap(identity.tabKey)]!.usesGlobalSettings)
    }

    func testLivePreferenceMutationPreservesCompatibilityFieldsAndOtherScopes() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var preferences = WorkspacePreferences(
            outputHistoryLimit: 4_321,
            showsTimestamps: true,
            usesFanFoldBackgrounds: true
        )
        preferences.globalTextWindowSettings.historyLimit = 765
        preferences.worldTextWindowSettings["other-world"] = .init(
            usesGlobalSettings: false,
            settings: .init(fontSize: 21)
        )
        WorkspacePreferencesStore.save(preferences, defaults: defaults)

        let edited = WorkspacePreferencesStore.update(defaults: defaults) {
            $0.theme.accentHex = "#123456"
        }

        XCTAssertEqual(edited.theme.accentHex, "#123456")
        XCTAssertEqual(edited.outputHistoryLimit, 4_321)
        XCTAssertTrue(edited.showsTimestamps)
        XCTAssertTrue(edited.usesFanFoldBackgrounds)
        XCTAssertEqual(edited.worldTextWindowSettings["other-world"]?.settings.fontSize, 21)
        XCTAssertFalse(edited.worldTextWindowSettings["other-world"]?.usesGlobalSettings ?? true)
    }

    func testRetiredAILayoutsArePrunedBeforeDecodingAndSavedIdempotently() throws {
        let isolatedDefaults = try WorkspaceUITestSupport.makeIsolatedDefaults()
        let suiteName = isolatedDefaults.suiteName
        let defaults = isolatedDefaults.defaults
        defer { defaults.removePersistentDomain(forName: suiteName) }

        func pane(_ value: String) -> [String: Any] { ["pane": ["_0": value]] }
        func tabs(_ values: [String], selected: String) -> [String: Any] {
            ["tabs": ["panes": values, "selected": selected]]
        }
        func split(_ first: Any, _ second: Any) -> [String: Any] {
            ["split": ["axis": "columns", "fraction": 0.7, "first": first, "second": second]]
        }

        let legacy = [
            "outputHistoryLimit": 2_100,
            "showsTimestamps": true,
            "characterNotes": ["world/character": "keep this note"],
            "workspaceLayout": split(pane("main"), tabs(["notes", "ai", "diagnostics"], selected: "ai")),
            "workspaceLayouts": [
                "world/empty-split": split(pane("main"), pane("ai")),
                "world/ai-only": tabs(["ai"], selected: "ai"),
            ],
        ] as [String: Any]
        defaults.set(try JSONSerialization.data(withJSONObject: legacy), forKey: "LumaMU.WorkspacePreferences.v1")

        let migrated = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(migrated.outputHistoryLimit, 2_100)
        XCTAssertTrue(migrated.showsTimestamps)
        XCTAssertEqual(migrated.characterNotes["world/character"], "keep this note")
        XCTAssertEqual(
            migrated.workspaceLayout,
            .split(
                axis: .columns,
                fraction: 0.7,
                first: .pane(.main),
                second: .tabs(panes: [.notes, .diagnostics], selected: .notes)
            )
        )
        XCTAssertEqual(migrated.workspaceLayouts["world/empty-split"], .pane(.main))
        XCTAssertEqual(migrated.workspaceLayouts["world/ai-only"], .tabbedRight)

        let firstSaved = try XCTUnwrap(defaults.data(forKey: "LumaMU.WorkspacePreferences.v1"))
        let savedObject = try XCTUnwrap(JSONSerialization.jsonObject(with: firstSaved) as? [String: Any])
        XCTAssertFalse(JSONSerialization.dataIsLegacyAIPane(savedObject))
        let repeated = WorkspacePreferencesStore.load(defaults: defaults)
        XCTAssertEqual(repeated, migrated)
        XCTAssertEqual(defaults.data(forKey: "LumaMU.WorkspacePreferences.v1"), firstSaved)
    }
}

private extension JSONSerialization {
    static func dataIsLegacyAIPane(_ value: Any) -> Bool {
        if let string = value as? String, string == "ai" { return true }
        if let values = value as? [Any] { return values.contains(where: dataIsLegacyAIPane) }
        if let object = value as? [String: Any] { return object.values.contains(where: dataIsLegacyAIPane) }
        return false
    }
}
