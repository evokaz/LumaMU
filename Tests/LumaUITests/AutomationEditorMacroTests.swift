import LumaAutomation
import AppKit
import LumaPersistence
@testable import LumaUI
import XCTest

@MainActor
final class AutomationEditorMacroTests: XCTestCase {
    func testMacroEditorCapturesKeysAndStagesApply() throws {
        let workspace = try AutomationEditorTestSupport.workspace(
            """
            Version=331
            Connections {
              KeyboardMacros2 { Active=true
                { Description="Folder" Folder=true Custom="keep"
                  KeyboardMacros2 { { Description="Child" Macro="north" key=Control+Alt+N Type=true } }
                }
              }
            }
            """
        )
        let library = ProfileLibrary(workspace: workspace)
        let editor = try AutomationEditorTestSupport.editor(library: library, kind: .macros)
        defer { editor.controller.close() }
        let window = try XCTUnwrap(editor.controller.window)
        _ = try AutomationEditorTestSupport.select(row: "Child", in: editor)
        let keyField = try AutomationEditorTestSupport.textField(identifier: "macroKeyCapture", in: editor.content)
        let click = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        ))
        keyField.mouseDown(with: click)
        XCTAssertTrue(window.firstResponder === keyField)
        keyField.keyDown(with: try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.control, .shift],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "m",
            charactersIgnoringModifiers: "m",
            isARepeat: false,
            keyCode: 46
        )))
        XCTAssertEqual(keyField.stringValue, "Control + Shift + M")
        XCTAssertEqual(keyField.accessibilityValue(), "Control + Shift + M")
        keyField.keyDown(with: try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "t",
            charactersIgnoringModifiers: "t",
            isARepeat: false,
            keyCode: 17
        )))
        XCTAssertEqual(keyField.stringValue, "Control + Shift + M", "Command-modified macro keys are rejected")

        let description = try AutomationEditorTestSupport.textField(identifier: "macroDescription", in: editor.content)
        description.stringValue = "Edited Child"
        try AutomationEditorTestSupport.button(identifier: "macroApply", in: editor.content).performClick(nil)

        XCTAssertEqual(library.workspace.macro(at: [0, 0], in: .global)?.description, "Edited Child")
        XCTAssertEqual(library.workspace.macro(at: [0, 0], in: .global)?.key, "Control+Shift+M")
        XCTAssertTrue(try library.workspace.renderedDocument().serialized().contains("Custom=\"keep\""))
        XCTAssertTrue(try library.workspace.renderedDocument().serialized().contains("Type=true"))
    }

    func testMacroEditorIndentAndOutdentUseWorkspaceMovementAPIs() throws {
        let library = ProfileLibrary(workspace: try AutomationEditorTestSupport.workspace(
            """
            Version=331
            Connections {
              KeyboardMacros2 { Active=true
                { Description="Folder" Folder=true
                  KeyboardMacros2 { { Description="Child" Macro="north" key=F1 } }
                }
                { Description="Second" Macro="south" key=F2 }
              }
            }
            """
        ))
        let editor = try AutomationEditorTestSupport.editor(library: library, kind: .macros)
        defer { editor.controller.close() }
        try AutomationEditorTestSupport.select(row: "Second", in: editor)
        try AutomationEditorTestSupport.button(identifier: "macroMoveIn", in: editor.content).performClick(nil)
        try AutomationEditorTestSupport.button(identifier: "macroApply", in: editor.content).performClick(nil)
        XCTAssertEqual(library.workspace.macro(at: [0, 1], in: .global)?.description, "Second")

        try AutomationEditorTestSupport.select(row: "Second", in: editor)
        try AutomationEditorTestSupport.button(identifier: "macroMoveOut", in: editor.content).performClick(nil)
        try AutomationEditorTestSupport.button(identifier: "macroApply", in: editor.content).performClick(nil)
        XCTAssertEqual(library.workspace.macro(at: [1], in: .global)?.description, "Second")
    }
}
