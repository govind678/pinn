# Pinnie

A single, pinnable rich text sticky note for macOS. Like Stickies.app, but it doesn't disappear behind your windows.

## What it does

Pinnie is one sticky note that can float above all other windows. Content is rich text with basic formatting, saved automatically.

## Features

- **Pin to front** -- toggle the note to float above all windows (`Cmd+P`)
- **Rich text** -- bold (`Cmd+B`), italic (`Cmd+I`), underline (`Cmd+U`)
- **6 color themes** -- yellow, green, blue, pink, purple, orange (in the titlebar and View menu)
- **Auto-save** -- content saved 2 seconds after last keystroke, plus on quit
- **Dark mode** -- adapts background and text colors automatically
- **Persists everything** -- note content (RTFD), window position/size (frame autosave), pin state and color (UserDefaults)
- **Visible across Spaces** -- the note joins all macOS Spaces
- **Single instance** -- reopening the app activates the existing window
- **Paste sanitization** -- pasted text is stripped to the system font, preserving only bold/italic traits

## Tech stack

- Swift + SwiftUI (app lifecycle, menus) + AppKit (`NSPanel`, `NSTextView`)
- No external dependencies
- macOS 14 Sonoma minimum

## Project structure

```
Pinnie/
├── PinnieApp.swift              # @main, AppDelegate, menu commands
├── Views/
│   ├── NoteView.swift           # NSViewRepresentable wrapping NSTextView
│   └── PinniePanel.swift        # NSPanel setup, titlebar controls, color palette
├── Services/
│   └── NotePersistence.swift    # Load/save RTFD to ~/Library/Application Support/Pinnie/
└── Assets.xcassets/             # App icon
```

## Build

Open `Pinnie.xcodeproj` in Xcode and build. No package dependencies to resolve.

## License

See [LICENSE](LICENSE).
