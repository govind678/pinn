import SwiftUI
import AppKit

// MARK: - Custom NSTextView subclass

final class PynnieTextView: NSTextView {

    static let defaultFontSize: CGFloat = 14
    static let minFontSize: CGFloat = 10
    static let maxFontSize: CGFloat = 28

    static var currentFontSize: CGFloat {
        let size = UserDefaults.standard.double(forKey: "fontSize")
        return size > 0 ? CGFloat(size) : defaultFontSize
    }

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
        let fontSize = Self.currentFontSize
        let baseFont = NSFont.systemFont(ofSize: fontSize)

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
            let newFont = NSFont(descriptor: descriptor, size: fontSize) ?? baseFont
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

    @objc func toggleUnderline(_ sender: Any?) {
        guard let textStorage = textStorage else { return }
        let range = selectedRange()
        guard range.length > 0 else {
            var attrs = typingAttributes
            let current = attrs[.underlineStyle] as? Int ?? 0
            attrs[.underlineStyle] = current == 0 ? NSUnderlineStyle.single.rawValue : 0
            typingAttributes = attrs
            return
        }
        textStorage.beginEditing()
        textStorage.enumerateAttribute(.underlineStyle, in: range, options: []) { value, attrRange, _ in
            let current = value as? Int ?? 0
            let newValue = current == 0 ? NSUnderlineStyle.single.rawValue : 0
            textStorage.addAttribute(.underlineStyle, value: newValue, range: attrRange)
        }
        textStorage.endEditing()
        didChangeText()
    }

    @objc func increaseFontSize(_ sender: Any?) {
        adjustFontSize(by: 1)
    }

    @objc func decreaseFontSize(_ sender: Any?) {
        adjustFontSize(by: -1)
    }

    private func adjustFontSize(by delta: CGFloat) {
        guard let textStorage = textStorage else { return }

        let newSize = (Self.currentFontSize + delta)
            .clamped(to: Self.minFontSize...Self.maxFontSize)
        UserDefaults.standard.set(Double(newSize), forKey: "fontSize")

        let fullRange = NSRange(location: 0, length: textStorage.length)
        textStorage.beginEditing()
        textStorage.enumerateAttribute(.font, in: fullRange, options: []) { value, attrRange, _ in
            guard let font = value as? NSFont else { return }
            let newFont = NSFontManager.shared.convert(font, toSize: newSize)
            textStorage.addAttribute(.font, value: newFont, range: attrRange)
        }
        textStorage.endEditing()

        // Update typing attributes for new text
        var attrs = typingAttributes
        if let font = attrs[.font] as? NSFont {
            attrs[.font] = NSFontManager.shared.convert(font, toSize: newSize)
            typingAttributes = attrs
        }

        didChangeText()
    }
}

private extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
        return Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

// MARK: - NSViewRepresentable

struct NoteView: NSViewRepresentable {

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
            .font: NSFont.systemFont(ofSize: PynnieTextView.currentFontSize),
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
