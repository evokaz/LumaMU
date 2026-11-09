import LumaAutomation
import AppKit
import LumaPersistence
@testable import LumaUI
import XCTest

@MainActor
final class AutomationEditorWorkflowTests: XCTestCase {
    func testAutomationDebuggerDisplaysTriggerSkipReasons() throws {
        let controller = AutomationDebugWindowController(kind: .triggers)
        defer { controller.close() }

        controller.append([
            .init(
                engine: .trigger,
                description: "Cooldown",
                pattern: "alert",
                input: "alert",
                matchCount: 0,
                output: "alert",
                reason: "Skipped: cooldown active"
            ),
        ])

        let text = try XCTUnwrap(
            AutomationEditorTestSupport.recursiveSubviews(of: controller.window?.contentView)
                .compactMap { $0 as? NSTextView }
                .first { $0.accessibilityIdentifier() == "triggersDebuggerLog" }
        )
        XCTAssertTrue(text.string.contains("reason: Skipped: cooldown active"))
    }

    func testTriggerSelectionPromptSavesDetailAndScopeValuesBeforeSwitching() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspace(
            """
            Version=331
            Connections {
              Triggers { Active=true AfterCount=2
                { Description="First" FindString { MatchText="one" } }
                { Description="Second" FindString { MatchText="two" } }
              }
            }
            """
        ))
        var decisions: [SettingsPromptDecision] = [.save]
        let editor = try AutomationEditorTestSupport.editor(
            library: library,
            kind: .triggers,
            promptDecisionProvider: { _ in decisions.removeFirst() }
        )
        defer { editor.controller.close() }
        _ = try AutomationEditorTestSupport.select(row: "First", in: editor)
        let secondRow = try XCTUnwrap(AutomationEditorTestSupport.row(titled: "Second", in: editor.outline))

        try AutomationEditorTestSupport.textField(identifier: "triggerDescription", in: editor.content).stringValue = "Edited First"
        try AutomationEditorTestSupport.textField(identifier: "triggerScopeAfterCount", in: editor.content).stringValue = "7"
        editor.outline.selectRowIndexes(.init(integer: secondRow), byExtendingSelection: false)
        editor.controller.outlineViewSelectionDidChange(.init(
            name: NSOutlineView.selectionDidChangeNotification,
            object: editor.outline
        ))

        XCTAssertEqual(library.workspace.trigger(at: [0], in: .global)?.description, "Edited First")
        XCTAssertEqual(library.workspace.triggerGroup(in: .global).afterCount, 7)
        XCTAssertEqual(try AutomationEditorTestSupport.textField(identifier: "triggerDescription", in: editor.content).stringValue, "Second")
    }

    func testAliasSelectionPromptCancelRestoresDetailValues() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspace(
            """
            Version=331
            Connections {
              Aliases {
                { Description="First" Replace="one" FindString.MatchText="one" }
                { Description="Second" Replace="two" FindString.MatchText="two" }
              }
            }
            """
        ))
        var decisions: [SettingsPromptDecision] = [.cancel]
        let editor = try AutomationEditorTestSupport.editor(
            library: library,
            kind: .aliases,
            promptDecisionProvider: { _ in decisions.removeFirst() }
        )
        defer { editor.controller.close() }
        let firstRow = try AutomationEditorTestSupport.select(row: "First", in: editor)
        let secondRow = try XCTUnwrap(AutomationEditorTestSupport.row(titled: "Second", in: editor.outline))
        try AutomationEditorTestSupport.textField(identifier: "aliasDescription", in: editor.content).stringValue = "Edited First"

        editor.outline.selectRowIndexes(.init(integer: secondRow), byExtendingSelection: false)
        editor.controller.outlineViewSelectionDidChange(.init(
            name: NSOutlineView.selectionDidChangeNotification,
            object: editor.outline
        ))

        XCTAssertEqual(try AutomationEditorTestSupport.textField(identifier: "aliasDescription", in: editor.content).stringValue, "Edited First")
        XCTAssertEqual(library.workspace.alias(at: [0], in: .global)?.description, "First")
        XCTAssertEqual(editor.outline.selectedRow, firstRow)
    }

    func testMacroSelectionPromptSavesDetailsBeforeSwitching() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspace(
            """
            Version=331
            Connections {
              KeyboardMacros2 { Active=true
                { Description="First" Macro="one" key=Control+Option+1 }
                { Description="Second" Macro="two" key=Control+Option+2 }
              }
            }
            """
        ))
        var decisions: [SettingsPromptDecision] = [.save]
        let editor = try AutomationEditorTestSupport.editor(
            library: library,
            kind: .macros,
            promptDecisionProvider: { _ in decisions.removeFirst() }
        )
        defer { editor.controller.close() }
        _ = try AutomationEditorTestSupport.select(row: "First", in: editor)
        let secondRow = try XCTUnwrap(AutomationEditorTestSupport.row(titled: "Second", in: editor.outline))
        try AutomationEditorTestSupport.textField(identifier: "macroDescription", in: editor.content).stringValue = "Edited First"

        editor.outline.selectRowIndexes(.init(integer: secondRow), byExtendingSelection: false)
        editor.controller.outlineViewSelectionDidChange(.init(
            name: NSOutlineView.selectionDidChangeNotification,
            object: editor.outline
        ))

        XCTAssertEqual(library.workspace.macro(at: [0], in: .global)?.description, "Edited First")
        XCTAssertEqual(try AutomationEditorTestSupport.textField(identifier: "macroDescription", in: editor.content).stringValue, "Second")
    }
}
