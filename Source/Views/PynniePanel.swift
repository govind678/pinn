import AppKit
import SwiftUI

final class PynniePanel: NSObject, NSWindowDelegate {

    static let overlayOpacity: CGFloat = 0.2

    let panel: NSPanel
    private var saveTask: Task<Void, Never>?
    private var titlebarHostingView: NSHostingView<TitlebarView>?
    private var overlayView: NSView?

    // MARK: - Color Palette

    struct NoteColor {
        let background: NSColor
        let darkBackground: NSColor
        let text: NSColor
    }

    static let colors: [String: NoteColor] = [
        "yellow": NoteColor(
            background: NSColor(red: 1.0, green: 0.976, blue: 0.769, alpha: 1),
            darkBackground: NSColor(red: 0.35, green: 0.34, blue: 0.25, alpha: 1),
            text: NSColor(red: 0.365, green: 0.251, blue: 0.216, alpha: 1)
        ),
        "green": NoteColor(
            background: NSColor(red: 0.784, green: 0.902, blue: 0.788, alpha: 1),
            darkBackground: NSColor(red: 0.25, green: 0.35, blue: 0.26, alpha: 1),
            text: NSColor(red: 0.180, green: 0.302, blue: 0.227, alpha: 1)
        ),
        "blue": NoteColor(
            background: NSColor(red: 0.733, green: 0.871, blue: 0.984, alpha: 1),
            darkBackground: NSColor(red: 0.22, green: 0.30, blue: 0.40, alpha: 1),
            text: NSColor(red: 0.102, green: 0.227, blue: 0.361, alpha: 1)
        ),
        "pink": NoteColor(
            background: NSColor(red: 0.973, green: 0.733, blue: 0.816, alpha: 1),
            darkBackground: NSColor(red: 0.40, green: 0.22, blue: 0.28, alpha: 1),
            text: NSColor(red: 0.361, green: 0.102, blue: 0.227, alpha: 1)
        ),
        "purple": NoteColor(
            background: NSColor(red: 0.820, green: 0.769, blue: 0.914, alpha: 1),
            darkBackground: NSColor(red: 0.28, green: 0.22, blue: 0.40, alpha: 1),
            text: NSColor(red: 0.227, green: 0.102, blue: 0.361, alpha: 1)
        ),
        "orange": NoteColor(
            background: NSColor(red: 1.0, green: 0.878, blue: 0.698, alpha: 1),
            darkBackground: NSColor(red: 0.40, green: 0.30, blue: 0.20, alpha: 1),
            text: NSColor(red: 0.361, green: 0.227, blue: 0.102, alpha: 1)
        ),
    ]

    // MARK: - Init

    override init() {
        let defaultFrame = NSRect(x: 200, y: 200, width: 300, height: 400)

        let panel = NSPanel(
            contentRect: defaultFrame,
            styleMask: [.titled, .closable, .resizable, .miniaturizable,
                        .nonactivatingPanel, .utilityWindow, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        let pinned = UserDefaults.standard.bool(forKey: "pinned")
        let colorName = UserDefaults.standard.string(forKey: "color") ?? "yellow"

        panel.setFrameAutosaveName("PynnieNote")
        panel.isFloatingPanel = pinned
        panel.hidesOnDeactivate = false
        panel.level = pinned ? .floating : .normal
        panel.isMovableByWindowBackground = true
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.collectionBehavior = .canJoinAllSpaces
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 220, height: 150)
        panel.isOpaque = false
        panel.backgroundColor = .clear

        self.panel = panel

        super.init()

        panel.delegate = self

        let colors = Self.noteColors(for: colorName)

        setupContent(colors: colors)
        setupTitlebarControls(pinned: pinned, colorName: colorName)
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        flushSave()
        NSApp.terminate(nil)
    }

    // MARK: - Content Setup

    private func setupContent(colors: NoteColor) {
        guard let contentView = panel.contentView else { return }

        // Visual effect view for translucency
        let effectView = NSVisualEffectView(frame: contentView.bounds)
        effectView.autoresizingMask = [.width, .height]
        effectView.blendingMode = .behindWindow
        effectView.material = .hudWindow
        effectView.state = .active

        // Color overlay — translucent tint
        let overlay = NSView(frame: contentView.bounds)
        overlay.autoresizingMask = [.width, .height]
        overlay.wantsLayer = true
        overlay.layer?.backgroundColor = colors.background.withAlphaComponent(Self.overlayOpacity).cgColor
        self.overlayView = overlay

        // NoteView (scroll view + text view)
        let noteView = NoteView(
            backgroundColor: .clear,
            textColor: colors.text,
            onTextChange: { [weak self] in
                self?.scheduleSave()
            }
        )
        let hostingView = NSHostingView(rootView: noteView)
        hostingView.frame = contentView.bounds
        hostingView.autoresizingMask = [.width, .height]

        contentView.addSubview(effectView)
        contentView.addSubview(overlay)
        contentView.addSubview(hostingView)
    }

    // MARK: - Titlebar Controls

    private func setupTitlebarControls(pinned: Bool, colorName: String) {
        // Find the titlebar container in the window's theme frame
        guard let themeFrame = panel.contentView?.superview else { return }

        // The titlebar container is typically the first subview of the theme frame
        // that contains the traffic light buttons
        guard let titlebarContainer = findTitlebarContainer(in: themeFrame) else { return }

        let titlebarView = TitlebarView(
            pinned: pinned,
            colorName: colorName,
            onTogglePin: { [weak self] in
                self?.togglePin()
            },
            onSetColor: { [weak self] color in
                self?.setColor(color)
            }
        )

        let hosting = NSHostingView(rootView: titlebarView)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        titlebarContainer.addSubview(hosting)

        NSLayoutConstraint.activate([
            hosting.trailingAnchor.constraint(equalTo: titlebarContainer.trailingAnchor, constant: -8),
            hosting.centerYAnchor.constraint(equalTo: titlebarContainer.centerYAnchor),
            hosting.heightAnchor.constraint(equalToConstant: 24),
        ])

        titlebarHostingView = hosting
    }

    private func findTitlebarContainer(in view: NSView) -> NSView? {
        // Look for NSTitlebarContainerView by class name
        let className = String(describing: type(of: view))
        if className.contains("NSTitlebarContainerView") {
            // Return the NSTitlebarView inside it
            for subview in view.subviews {
                let subClassName = String(describing: type(of: subview))
                if subClassName.contains("NSTitlebarView") {
                    return subview
                }
            }
            return view
        }
        for subview in view.subviews {
            if let found = findTitlebarContainer(in: subview) {
                return found
            }
        }
        return nil
    }

    // MARK: - Public API

    func show() {
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func setPinned(_ pinned: Bool) {
        UserDefaults.standard.set(pinned, forKey: "pinned")
        panel.isFloatingPanel = pinned
        panel.level = pinned ? .floating : .normal
        refreshTitlebar()
    }

    func setColor(_ colorName: String) {
        UserDefaults.standard.set(colorName, forKey: "color")
        let colors = Self.noteColors(for: colorName)

        // Update overlay tint
        overlayView?.layer?.backgroundColor = colors.background.withAlphaComponent(Self.overlayOpacity).cgColor

        // Update text colors
        if let textView = findTextView(in: panel.contentView!) {
            textView.insertionPointColor = colors.text
            if let textStorage = textView.textStorage {
                let fullRange = NSRange(location: 0, length: textStorage.length)
                if fullRange.length > 0 {
                    textStorage.addAttribute(.foregroundColor, value: colors.text, range: fullRange)
                }
            }
            var attrs = textView.typingAttributes
            attrs[.foregroundColor] = colors.text
            textView.typingAttributes = attrs
        }

        refreshTitlebar()
    }

    func flushSave() {
        saveTask?.cancel()
        saveNow()
    }

    // MARK: - Private

    private func togglePin() {
        let current = UserDefaults.standard.bool(forKey: "pinned")
        setPinned(!current)
    }

    private func refreshTitlebar() {
        let pinned = UserDefaults.standard.bool(forKey: "pinned")
        let colorName = UserDefaults.standard.string(forKey: "color") ?? "yellow"

        let titlebarView = TitlebarView(
            pinned: pinned,
            colorName: colorName,
            onTogglePin: { [weak self] in
                self?.togglePin()
            },
            onSetColor: { [weak self] color in
                self?.setColor(color)
            }
        )
        titlebarHostingView?.rootView = titlebarView
    }

    // MARK: - Auto-Save

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            saveNow()
        }
    }

    private func saveNow() {
        guard let contentView = panel.contentView else { return }
        if let textView = findTextView(in: contentView) {
            if let attrString = textView.textStorage {
                NotePersistence.save(NSAttributedString(attributedString: attrString))
            }
        }
    }

    private func findTextView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView {
            return textView
        }
        for subview in view.subviews {
            if let found = findTextView(in: subview) {
                return found
            }
        }
        return nil
    }

    // MARK: - Helpers

    static func noteColors(for name: String) -> NoteColor {
        let color = colors[name] ?? colors["yellow"]!
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return NoteColor(
            background: isDark ? color.darkBackground : color.background,
            darkBackground: color.darkBackground,
            text: isDark ? NSColor.white.withAlphaComponent(0.9) : color.text
        )
    }
}

// MARK: - Titlebar SwiftUI View

struct TitlebarView: View {

    let pinned: Bool
    let colorName: String
    let onTogglePin: () -> Void
    let onSetColor: (String) -> Void

    private let colorOptions = ["yellow", "green", "blue", "pink", "purple", "orange"]

    var body: some View {
        HStack(spacing: 6) {
            // Color picker dots
            ForEach(colorOptions, id: \.self) { color in
                Circle()
                    .fill(Self.swiftUIColor(for: color))
                    .frame(width: 11, height: 11)
                    .padding(1.5)
                    .overlay(
                        Circle()
                            .stroke(color == colorName ? Color.primary.opacity(0.45) : Color.clear, lineWidth: 1)
                    )
                    .contentShape(Circle())
                    .onTapGesture { onSetColor(color) }
            }

            Rectangle()
                .fill(Color.primary.opacity(0.15))
                .frame(width: 1, height: 12)
                .padding(.horizontal, 2)

            // Pin button
            Button(action: onTogglePin) {
                Image(systemName: pinned ? "pin.fill" : "pin")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(pinned ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .help(pinned ? "Unpin from front" : "Pin to front")
        }
    }

    static func swiftUIColor(for name: String) -> Color {
        switch name {
        case "yellow": return Color(red: 1.0, green: 0.976, blue: 0.769)
        case "green":  return Color(red: 0.784, green: 0.902, blue: 0.788)
        case "blue":   return Color(red: 0.733, green: 0.871, blue: 0.984)
        case "pink":   return Color(red: 0.973, green: 0.733, blue: 0.816)
        case "purple": return Color(red: 0.820, green: 0.769, blue: 0.914)
        case "orange": return Color(red: 1.0, green: 0.878, blue: 0.698)
        default:       return Color(red: 1.0, green: 0.976, blue: 0.769)
        }
    }
}
