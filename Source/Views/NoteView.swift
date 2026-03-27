import SwiftUI
import AppKit

// MARK: - Custom NSTextView subclass

final class PynnieTextView: NSTextView {

    var onTextChange: (() -> Void)?

    override func paste(_ sender: Any?) {
        super.paste(sender)
        stripPastedContentToSystemFont()
    }

    override func pasteAsRichText(_ sender: Any?) {
        super.pasteAsRichText(sender)
        stripPastedContentToSystemFont()
    }

    private func stripPastedContentToSystemFont() {
        guard let textStorage = textStorage else { return }
        let fullRange = NSRange(location: 0, length: textStorage.length)
        let baseFont = NSFont.systemFont(ofSize: 14)

        textStorage.beginEditing()
        textStorage.enumerateAttribute(.font, in: fullRange, options: []) { value, range, _ in
            guard let existingFont = value as? NSFont else { return }
            let traits = existingFont.fontDescriptor.symbolicTraits
            var descriptor = baseFont.fontDescriptor
            // Preserve bold
            if traits.contains(.bold) {
                descriptor = descriptor.withSymbolicTraits(.bold)
            }
            // Preserve italic
            if traits.contains(.italic) {
                descriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.italic))
            }
            let newFont = NSFont(descriptor: descriptor, size: 14) ?? baseFont
            textStorage.addAttribute(.font, value: newFont, range: range)
        }
        textStorage.endEditing()
    }

    override func didChangeText() {
        super.didChangeText()
        onTextChange?()
    }

    @objc func toggleBold(_ sender: Any?) {
        guard let textStorage = textStorage else { return }
        let range = selectedRange()
        guard range.length > 0 else {
            // Toggle typing attributes for future text
            var attrs = typingAttributes
            if let font = attrs[.font] as? NSFont {
                let fm = NSFontManager.shared
                let newFont = fm.convert(font, toHaveTrait: font.fontDescriptor.symbolicTraits.contains(.bold) ? .unboldFontMask : .boldFontMask)
                attrs[.font] = newFont
                typingAttributes = attrs
            }
            return
        }
        textStorage.beginEditing()
        textStorage.enumerateAttribute(.font, in: range, options: []) { value, attrRange, _ in
            guard let font = value as? NSFont else { return }
            let fm = NSFontManager.shared
            let newFont = fm.convert(font, toHaveTrait: font.fontDescriptor.symbolicTraits.contains(.bold) ? .unboldFontMask : .boldFontMask)
            textStorage.addAttribute(.font, value: newFont, range: attrRange)
        }
        textStorage.endEditing()
        didChangeText()
    }

    @objc func toggleItalic(_ sender: Any?) {
        guard let textStorage = textStorage else { return }
        let range = selectedRange()
        guard range.length > 0 else {
            var attrs = typingAttributes
            if let font = attrs[.font] as? NSFont {
                let fm = NSFontManager.shared
                let newFont = fm.convert(font, toHaveTrait: font.fontDescriptor.symbolicTraits.contains(.italic) ? .unitalicFontMask : .italicFontMask)
                attrs[.font] = newFont
                typingAttributes = attrs
            }
            return
        }
        textStorage.beginEditing()
        textStorage.enumerateAttribute(.font, in: range, options: []) { value, attrRange, _ in
            guard let font = value as? NSFont else { return }
            let fm = NSFontManager.shared
            let newFont = fm.convert(font, toHaveTrait: font.fontDescriptor.symbolicTraits.contains(.italic) ? .unitalicFontMask : .italicFontMask)
            textStorage.addAttribute(.font, value: newFont, range: attrRange)
        }
        textStorage.endEditing()
        didChangeText()
    }
}

// MARK: - NSViewRepresentable

struct NoteView: NSViewRepresentable {

    let backgroundColor: NSColor
    let textColor: NSColor
    let onTextChange: () -> Void

    final class Coordinator: NSObject {
        var textView: PynnieTextView?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false

        let textView = PynnieTextView()
        textView.isRichText = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.usesFontPanel = false
        textView.usesRuler = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.drawsBackground = false
        textView.backgroundColor = .clear
        textView.insertionPointColor = textColor

        // Default typing attributes
        textView.typingAttributes = [
            .font: NSFont.systemFont(ofSize: 14),
            .foregroundColor: textColor
        ]

        textView.textContainer?.widthTracksTextView = true

        // Load persisted content
        let content = NotePersistence.load()
        if content.length > 0 {
            textView.textStorage?.setAttributedString(content)
        }

        textView.onTextChange = onTextChange

        scrollView.documentView = textView
        context.coordinator.textView = textView

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = context.coordinator.textView else { return }
        textView.insertionPointColor = textColor

        // Update existing text color
        if let textStorage = textView.textStorage {
            let fullRange = NSRange(location: 0, length: textStorage.length)
            if fullRange.length > 0 {
                textStorage.addAttribute(.foregroundColor, value: textColor, range: fullRange)
            }
        }

        // Update typing attributes for new text
        var attrs = textView.typingAttributes
        attrs[.foregroundColor] = textColor
        textView.typingAttributes = attrs
    }
}
