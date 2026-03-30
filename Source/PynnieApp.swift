import SwiftUI
import AppKit

@main
struct PynnieApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @AppStorage("pinned") private var pinned = false
    @AppStorage("color") private var currentColor = "yellow"

    var body: some Scene {
        // Empty settings scene — we manage our own panel via AppDelegate
        Settings {
            EmptyView()
        }
        .commands {
            // Remove default menus
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .systemServices) {}
            // Disable the Settings menu item (Cmd+,)
            CommandGroup(replacing: .appSettings) {}

            // Format menu: text styling and font size
            CommandGroup(replacing: .textFormatting) {
                Button {
                    NSApp.sendAction(#selector(PynnieTextView.toggleBold(_:)), to: nil, from: nil)
                } label: {
                    Label("Bold", systemImage: "bold")
                }
                .keyboardShortcut("b", modifiers: .command)

                Button {
                    NSApp.sendAction(#selector(PynnieTextView.toggleItalic(_:)), to: nil, from: nil)
                } label: {
                    Label("Italic", systemImage: "italic")
                }
                .keyboardShortcut("i", modifiers: .command)

                Button {
                    NSApp.sendAction(#selector(PynnieTextView.toggleUnderline(_:)), to: nil, from: nil)
                } label: {
                    Label("Underline", systemImage: "underline")
                }
                .keyboardShortcut("u", modifiers: .command)

                Divider()

                Button {
                    NSApp.sendAction(#selector(PynnieTextView.increaseFontSize(_:)), to: nil, from: nil)
                } label: {
                    Label("Increase Font Size", systemImage: "textformat.size.larger")
                }
                .keyboardShortcut("]", modifiers: .command)

                Button {
                    NSApp.sendAction(#selector(PynnieTextView.decreaseFontSize(_:)), to: nil, from: nil)
                } label: {
                    Label("Decrease Font Size", systemImage: "textformat.size.smaller")
                }
                .keyboardShortcut("[", modifiers: .command)
            }

            // Replace the default View menu contents with our own
            CommandGroup(replacing: .toolbar) {
                Button {
                    AppDelegate.shared?.togglePin()
                } label: {
                    Label(pinned ? "Unpin from Front" : "Pin to Front",
                          systemImage: pinned ? "pin.fill" : "pin")
                }
                .keyboardShortcut("p", modifiers: .command)

                Divider()

                Menu {
                    ForEach(["yellow", "green", "blue", "pink", "purple", "orange"], id: \.self) { color in
                        Button("\(currentColor == color ? "✓ " : "")\(color.capitalized)") {
                            AppDelegate.shared?.setColor(color)
                        }
                    }
                } label: {
                    Label("Color", systemImage: "circle.hexagonpath")
                }
            }
        }
    }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    static weak var shared: AppDelegate?

    private var pynniePanel: PynniePanel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure only one instance runs
        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier!)
        if runningApps.count > 1 {
            // Another instance is already running — activate it and quit this one
            for app in runningApps where app != NSRunningApplication.current {
                app.activate()
            }
            NSApp.terminate(nil)
            return
        }

        AppDelegate.shared = self

        NotePersistence.ensureContainer()

        pynniePanel = PynniePanel()
        pynniePanel.show()

        // Observe appearance changes for color updates
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(appearanceChanged),
            name: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil
        )
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        pynniePanel?.flushSave()
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        pynniePanel?.show()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    // MARK: - Actions

    func togglePin() {
        let current = UserDefaults.standard.bool(forKey: "pinned")
        pynniePanel?.setPinned(!current)
    }

    func setColor(_ color: String) {
        pynniePanel?.setColor(color)
    }

    @objc private func appearanceChanged() {
        let colorName = UserDefaults.standard.string(forKey: "color") ?? "yellow"
        pynniePanel?.setColor(colorName)
    }
}
