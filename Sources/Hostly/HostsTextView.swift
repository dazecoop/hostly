import AppKit
import SwiftUI

/// A plain-text editor for the hosts file: monospaced, with undo, find,
/// copy and paste, and comment lines dimmed.
struct HostsTextView: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.scrollerStyle = .overlay
        let view = scroll.documentView as! NSTextView
        view.delegate = context.coordinator
        view.textStorage?.delegate = context.coordinator
        view.isRichText = false
        view.importsGraphics = false
        view.allowsUndo = true
        view.usesFindBar = true
        view.isIncrementalSearchingEnabled = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isContinuousSpellCheckingEnabled = false
        view.isGrammarCheckingEnabled = false
        view.isAutomaticLinkDetectionEnabled = false
        view.smartInsertDeleteEnabled = false
        view.font = Coordinator.font
        view.textColor = .labelColor
        view.drawsBackground = false
        view.textContainerInset = NSSize(width: 14, height: 14)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = 1.15
        view.defaultParagraphStyle = paragraph
        view.typingAttributes = Coordinator.base
        view.string = text
        view.isEditable = isEditable
        view.isSelectable = true
        context.coordinator.colorComments(view.textStorage)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let view = scroll.documentView as! NSTextView
        context.coordinator.parent = self
        if view.string != text {
            view.string = text
            view.undoManager?.removeAllActions()
        }
        if view.isEditable != isEditable {
            view.isEditable = isEditable
            if isEditable { view.window?.makeFirstResponder(view) }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {
        var parent: HostsTextView
        init(_ parent: HostsTextView) { self.parent = parent }

        static let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        static var base: [NSAttributedString.Key: Any] {
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineHeightMultiple = 1.15
            return [.font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraph]
        }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            parent.text = view.string
        }

        func textStorage(_ storage: NSTextStorage, didProcessEditing mask: NSTextStorageEditActions,
                         range: NSRange, changeInLength: Int) {
            guard mask.contains(.editedCharacters) else { return }
            colorComments(storage)
        }

        /// Plain text throughout; lines (or tails) after a # read quieter.
        func colorComments(_ storage: NSTextStorage?) {
            guard let storage else { return }
            let all = NSRange(location: 0, length: storage.length)
            storage.setAttributes(Self.base, range: all)
            let text = storage.string as NSString
            text.enumerateSubstrings(in: all, options: [.byLines, .substringNotRequired]) { _, line, _, _ in
                let hash = text.range(of: "#", range: line)
                guard hash.location != NSNotFound else { return }
                let comment = NSRange(location: hash.location, length: NSMaxRange(line) - hash.location)
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: comment)
            }
        }
    }
}
