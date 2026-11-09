import LumaAutomation
import AppKit
import LumaPersistence
@testable import LumaUI
import XCTest

@MainActor
final class AutomationEditorAliasTests: XCTestCase {
    func testAliasEditorRendersReferenceLayoutAndEditsNestedAlias() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspaceWithNestedGlobalAlias())
        let editor = try AutomationEditorTestSupport.editor(library: library, kind: .aliases)
        defer { editor.controller.close() }

        try AutomationEditorTestSupport.select(row: "Child", in: editor)
        let description = try AutomationEditorTestSupport.textField(identifier: "aliasDescription", in: editor.content)
        description.stringValue = "Edited Child"
        let example = try AutomationEditorTestSupport.textView(identifier: "aliasTestString", in: editor.content)
        example.string = "x"
        let replacement = try AutomationEditorTestSupport.textView(identifier: "aliasReplacement", in: editor.content)
        replacement.string = "edited"
        try AutomationEditorTestSupport.button(identifier: "aliasApply", in: editor.content).performClick(nil)

        let edited = try XCTUnwrap(library.workspace.alias(at: [0, 0], in: .global))
        XCTAssertEqual(edited.description, "Edited Child")
        XCTAssertEqual(edited.example, "x")
        XCTAssertEqual(edited.replacement, "edited")
    }

    func testAliasProcessingOptionsBelongToSelectedAliasAndPersist() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspaceWithNestedGlobalAlias())
        let editor = try AutomationEditorTestSupport.editor(library: library, kind: .aliases)
        defer { editor.controller.close() }
        try AutomationEditorTestSupport.select(row: "Child", in: editor)

        let process = try AutomationEditorTestSupport.button(identifier: "aliasProcessAliases", in: editor.content)
        let echo = try AutomationEditorTestSupport.button(identifier: "aliasEcho", in: editor.content)
        let commands = try AutomationEditorTestSupport.button(identifier: "aliasProcessCommands", in: editor.content)
        XCTAssertEqual(process.state, .on)
        XCTAssertEqual(echo.state, .on)
        XCTAssertEqual(commands.state, .off)

        process.performClick(nil)
        echo.performClick(nil)
        commands.performClick(nil)
        XCTAssertEqual(process.state, .off)
        XCTAssertEqual(echo.state, .off)
        XCTAssertEqual(commands.state, .on)
        try AutomationEditorTestSupport.button(identifier: "aliasApply", in: editor.content).performClick(nil)

        let edited = try XCTUnwrap(library.workspace.alias(at: [0, 0], in: .global))
        XCTAssertFalse(edited.active)
        XCTAssertFalse(edited.echo)
        XCTAssertTrue(edited.processCommands)
        XCTAssertTrue(try library.workspace.renderedDocument().serialized().contains("ProcessCommands=true"))
    }

    func testAliasFolderDisablesProcessingControlsAndSamplesCopyIndependently() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspaceWithNestedGlobalAlias())
        let editor = try AutomationEditorTestSupport.editor(library: library, kind: .aliases)
        defer { editor.controller.close() }
        try AutomationEditorTestSupport.select(row: "Folder", in: editor)

        XCTAssertEqual(try AutomationEditorTestSupport.button(identifier: "aliasFolder", in: editor.content).state, .on)
        XCTAssertFalse(try AutomationEditorTestSupport.button(identifier: "aliasRegularExpression", in: editor.content).isEnabled)
        XCTAssertFalse(try AutomationEditorTestSupport.textView(identifier: "aliasTestString", in: editor.content).isEditable)
        XCTAssertFalse(try AutomationEditorTestSupport.textView(identifier: "aliasReplacement", in: editor.content).isEditable)

        let samples = try XCTUnwrap(
            AutomationEditorTestSupport.recursiveSubviews(of: editor.content)
                .compactMap { $0 as? NSOutlineView }
                .first { $0.accessibilityIdentifier() == "aliasSamplesOutline" }
        )
        let sampleRow = try XCTUnwrap(AutomationEditorTestSupport.row(titled: "Repeat 'buy torch' command n times", in: samples))
        samples.selectRowIndexes(.init(integer: sampleRow), byExtendingSelection: false)
        try AutomationEditorTestSupport.button(identifier: "aliasCopy", in: editor.content).performClick(nil)

        XCTAssertEqual(library.workspace.alias(at: [0, 1], in: .global)?.description, "Repeat 'buy torch' command n times")
        XCTAssertEqual(library.workspace.alias(at: [0, 1], in: .global)?.example, "bt 5")
    }
}
