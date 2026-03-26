import SwiftUI
import AppKit

@main
struct PinnApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Empty settings scene — we manage our own panel
        Settings {
            EmptyView()
        }
        .commands {
            // Remove default menus
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .systemServices) {}
            CommandGroup(replacing: .textFormatting) {}

            // Edit menu: formatting commands
            CommandGroup(after: .pasteboard) {
                Divider()
                Button("Bold") {
                    NSApp.sendAction(#selector(PinnTextView.toggleBold(_:)), to: nil, from: nil)
                }
                .keyboardShortcut("b", modifiers: .command)

                Button("Italic") {
                    NSApp.sendAction(#selector(PinnTextView.toggleItalic(_:)), to: nil, from: nil)
                }
                .keyboardShortcut("i", modifiers: .command)

                Button("Underline") {
                    NSApp.sendAction(#selector(NSText.underline(_:)), to: nil, from: nil)
                }
                .keyboardShortcut("u", modifiers: .command)
            }

            // View menu
            CommandMenu("View") {
                let pinned = UserDefaults.standard.bool(forKey: "pinned")
                Button("\(pinned ? "✓ " : "")Pin to Front") {
                    AppDelegate.shared?.togglePin()
                }
                .keyboardShortcut("p", modifiers: .command)

                Divider()

                let currentColor = UserDefaults.standard.string(forKey: "color") ?? "yellow"
                Menu("Color") {
                    ForEach(["yellow", "green", "blue", "pink", "purple", "orange"], id: \.self) { color in
                        Button("\(currentColor == color ? "✓ " : "")\(color.capitalized)") {
                            AppDelegate.shared?.setColor(color)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    static weak var shared: AppDelegate?

    private var pinnPanel: PinnPanel!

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

        pinnPanel = PinnPanel()
        pinnPanel.show()

        // Observe appearance changes for color updates
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(appearanceChanged),
            name: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil
        )
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        pinnPanel?.flushSave()
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        pinnPanel?.show()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    // MARK: - Actions

    func togglePin() {
        let current = UserDefaults.standard.bool(forKey: "pinned")
        pinnPanel?.setPinned(!current)
    }

    func setColor(_ color: String) {
        pinnPanel?.setColor(color)
    }

    @objc private func appearanceChanged() {
        let colorName = UserDefaults.standard.string(forKey: "color") ?? "yellow"
        pinnPanel?.setColor(colorName)
    }
}
