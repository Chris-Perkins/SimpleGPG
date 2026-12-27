import SwiftUI
import AppKit

struct PlainText: NSViewRepresentable {
    @Binding var text: String
    var label: String
    var mono = false
    var readOnly = false
    @Environment(\.isEnabled) private var enabled

    func makeCoordinator() -> Coordinator { Coordinator($text) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let value: Binding<String>
        init(_ value: Binding<String>) { self.value = value }
        let history = UndoManager()
        func undoManager(for view: NSTextView) -> UndoManager? { history }

        func textDidChange(_ notification: Notification) {
            if let editor = notification.object as? NSTextView {
                value.wrappedValue = editor.string
            }
        }
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let editor = scroll.documentView as! NSTextView
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.autohidesScrollers = true
        editor.drawsBackground = false
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.isAutomaticDataDetectionEnabled = false
        if #available(macOS 15.0, *) { editor.writingToolsBehavior = .none }
        editor.textContainerInset = NSSize(width: 15, height: 18)
        editor.delegate = context.coordinator
        editor.setAccessibilityLabel(label)
        DispatchQueue.main.async { editor.window?.makeFirstResponder(editor) }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let editor = scroll.documentView as! NSTextView
        editor.isEditable = enabled && !readOnly
        editor.isSelectable = true
        let font = mono ? NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
                        : NSFont.systemFont(ofSize: 16)
        if editor.font != font { editor.font = font }
        if editor.string != text {
            context.coordinator.history.removeAllActions()
            editor.string = text
            editor.scrollToBeginningOfDocument(nil)
        }
    }
}
