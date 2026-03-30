# Pynnie — Technical Specification

> A single, Pynnieable rich text sticky note for macOS.

---

## 1. Product Overview

**Problem:** macOS Stickies windows disappear behind the active application.

**Solution:** One sticky note window with a toggle to pin it above all other windows. Content is rich text with basic formatting (bold, italic, underline) and adjustable font size. Persisted automatically.

**Non-goals:** Multiple notes, font selection, strikethrough, image embedding, cloud sync, file management (no Save, Save As, Open), collaboration, markdown.

---

## 2. Technology Stack

| Layer              | Choice                         | Rationale                                                 |
|--------------------|--------------------------------|-----------------------------------------------------------|
| Language           | Swift                          | Modern, performant, first-class Apple support             |
| UI Framework       | SwiftUI (menus, app lifecycle) | Declarative menu/command definitions                      |
| Window Management  | AppKit — `NSPanel`             | Native floating panel support via `isFloatingPanel`       |
| Text Editing       | AppKit — `NSTextView`          | Native rich text with ⌘B/⌘I/⌘U for free                 |
| Persistence        | RTFD + UserDefaults + NSWindow frame autosave | Native APIs for all persistence — zero custom serialization |
| Build System       | Xcode                          | Standard Apple toolchain                                  |
| Min Deployment     | macOS 14 Sonoma                | SwiftUI maturity + modern window APIs                     |

**External dependencies:** None.

---

## 3. Persistence

Three native mechanisms, no custom serialization:

### Note Content — RTFD

Single file: `~/Library/Application Support/Pynnie/note.rtfd`

`NSTextView` reads/writes RTFD natively via `readRTFD(from:)` and `rtfd(from:documentAttributes:)`. RTFD is a directory bundle (flat file wrapper) — handles embedded attachments if ever needed, and `NSTextView` treats it identically to RTF. Create `~/Library/Application Support/Pynnie/` on first launch if absent.

### Window Frame — NSWindow Frame Autosave

```swift
panel.setFrameAutosaveName("PynnieNote")
```

One line. macOS automatically persists and restores window position and size between launches. Stored invisibly in the app's preferences domain. Handles off-screen recovery automatically when display configuration changes.

### App State — UserDefaults

Three values:

| Key        | Type   | Default  | Notes                                  |
|------------|--------|----------|----------------------------------------|
| `pinned`   | Bool   | false    | Whether window floats above all others |
| `color`    | String | "yellow" | Note color theme identifier            |
| `fontSize` | Double | 14       | Current font size in points (10–28)    |

```swift
UserDefaults.standard.bool(forKey: "pinned")
UserDefaults.standard.string(forKey: "color") ?? "yellow"
UserDefaults.standard.double(forKey: "fontSize")  // 0 → default 14
```

Read on launch, write immediately on change. No debouncing needed — `UserDefaults` batches writes internally.

---

## 4. Rich Text Editing

Custom `PynnieTextView` subclass of `NSTextView` with `@objc` methods for formatting:

| Shortcut | Action              | Implementation                                          |
|----------|---------------------|---------------------------------------------------------|
| ⌘B       | Bold                | `NSFontManager` toggles bold trait on selection         |
| ⌘I       | Italic              | `NSFontManager` toggles italic trait on selection       |
| ⌘U       | Underline           | Toggles `NSAttributedString.Key.underlineStyle`         |
| ⌘]       | Increase Font Size  | Increases all text by 1pt, persists to UserDefaults     |
| ⌘[       | Decrease Font Size  | Decreases all text by 1pt, persists to UserDefaults     |

Bold, italic, and underline operate on the current selection (or typing attributes if no selection). Font size changes apply to all text globally.

### Font

System font at a user-adjustable size (default 14pt, range 10–28pt). No font picker. The size is persisted via UserDefaults and restored on launch. Pasted content is normalized to the current font size.

---

## 5. Architecture

```
Pynnie/
├── PynnieApp.swift              # @main, App lifecycle, menu commands
├── Views/
│   ├── NoteView.swift         # NSViewRepresentable wrapping NSTextView
│   └── PynniePanel.swift        # NSPanel setup and floating logic
├── Services/
│   └── NotePersistence.swift  # Load/save RTFD content
└── Resources/
    └── Assets.xcassets        # App icon
```

### Key Components

**`NoteView` (NSViewRepresentable) + `PynnieTextView` (NSTextView subclass)**
Wraps `PynnieTextView` in a `NSScrollView`. Responsibilities:
- Display rich text content
- Report text changes back to trigger auto-save
- Strip pasted content to system font at current size (override `paste(_:)`)
- Toggle bold, italic, underline via `@objc` methods (responder chain)
- Increase/decrease font size globally with persistence
- Configured with: `isRichText = true`, `isEditable = true`, `allowsUndo = true`
- Uses system font at user-adjustable size (default 14pt)

**`PynniePanel`**
Creates and configures `NSPanel` with `setFrameAutosaveName("PynnieNote")`. Hosts `NoteView` via `NSHostingView`. Reads `pinned`/`color`/`fontSize` from `UserDefaults`. Manages floating state, color updates, and titlebar controls.

**`NotePersistence`**
Two functions:
- `load() -> NSAttributedString` — read `note.rtfd` via `NSAttributedString(url:documentAttributes:)`
- `save(_ content: NSAttributedString)` — write via `rtfd(from:documentAttributes:)` + `FileWrapper`

No Models directory. No custom parser. Window frame is handled by AppKit. `pinned`/`color`/`fontSize` are in `UserDefaults`.

---

## 6. Window Management

### NSPanel Configuration

```swift
let panel = NSPanel(
    contentRect: frame,
    styleMask: [.titled, .closable, .resizable, .miniaturizable,
                .utilityWindow, .fullSizeContentView],
    backing: .buffered,
    defer: false
)
panel.isFloatingPanel = pinned
panel.hidesOnDeactivate = false       // Don't hide when app loses focus
panel.level = pinned ? .floating : .normal
panel.isMovableByWindowBackground = true
panel.titlebarAppearsTransparent = true
panel.titleVisibility = .hidden
panel.backgroundColor = .clear
panel.collectionBehavior = .canJoinAllSpaces  // Visible across Spaces
```

### Pin Toggle

1. Toggle `UserDefaults.standard.set(!pinned, forKey: "pinned")`
2. Set `panel.level = pinned ? .floating : .normal`
3. Set `panel.isFloatingPanel = pinned`

### Fullscreen Apps

Notes join all Spaces via `canJoinAllSpaces` but do NOT float above fullscreen apps. Accepted macOS limitation.

### Off-Screen Recovery

Handled automatically by `setFrameAutosaveName`. macOS cascades the window to a visible position if the saved frame is off-screen. No custom code needed.

---

## 7. Menu Structure

```
Pynnie
├── About Pynnie
├── ─────────
├── Hide Pynnie                    (⌘H)
├── Hide Others                  (⌥⌘H)
├── Show All
├── ─────────
└── Quit Pynnie                    (⌘Q)

Edit
├── Undo                         (⌘Z)
├── Redo                         (⇧⌘Z)
├── ─────────
├── Cut                          (⌘X)
├── Copy                         (⌘C)
├── Paste                        (⌘V)
├── Select All                   (⌘A)

Format
├── Bold                         (⌘B)
├── Italic                       (⌘I)
├── Underline                    (⌘U)
├── ─────────
├── Increase Font Size           (⌘])
├── Decrease Font Size           (⌘[)

View
├── Pin to Front / Unpin         (⌘P)      [icon: pin / pin.fill]
├── ─────────
├── Color ►                                 [icon: paintpalette]
│   ├── Yellow
│   ├── Green
│   ├── Blue
│   ├── Pink
│   ├── Purple
│   └── Orange
```

No File menu. No Window menu. Menu items use SF Symbols for icons.

---

## 8. Color Palette

| Name   | Background | Text      |
|--------|-----------|-----------|
| Yellow | `#FFF9C4` | `#5D4037` |
| Green  | `#C8E6C9` | `#2E4D3A` |
| Blue   | `#BBDEFB` | `#1A3A5C` |
| Pink   | `#F8BBD0` | `#5C1A3A` |
| Purple | `#D1C4E9` | `#3A1A5C` |
| Orange | `#FFE0B2` | `#5C3A1A` |

Respect macOS dark mode — shift backgrounds slightly darker, maintain contrast.

---

## 9. Auto-Save

All saving is automatic. No manual save action.

**Content (RTFD):**
1. Text changes trigger a debounced save — **2 seconds** after last keystroke
2. On quit: flush any pending save synchronously
3. Implementation: cancel previous `Task`, start new `Task.sleep(for: .seconds(2))`, then write

**Window frame:** Handled automatically by `setFrameAutosaveName`. No custom code.

**Pin state, color & font size:** Written to `UserDefaults` immediately on change. `UserDefaults` batches disk writes internally.

---

## 10. Lifecycle

### First Launch
1. Create `~/Library/Application Support/Pynnie/` if absent
2. Create default empty `note.rtfd`
3. Open window at default position (frame autosave has nothing yet, so use defaults)

### Subsequent Launches
1. `setFrameAutosaveName` restores window position/size automatically
2. Read `pinned`/`color`/`fontSize` from `UserDefaults`
3. Read `note.rtfd` → load attributed string into `NSTextView`

### Quit
1. Flush pending content auto-save
2. Exit (frame is already persisted by AppKit; `UserDefaults` is already written)

---

## 11. Edge Cases

### Off-screen window
Handled by `setFrameAutosaveName` — macOS recovers automatically.

### Corrupted or missing `note.rtfd`
File missing, empty, or invalid → create fresh empty RTFD. Don't crash. `UserDefaults` keys missing → use defaults (`pinned: false`, `color: "yellow"`, `fontSize: 14`).

### Concurrent external edits
Not handled. Pynnie owns these files exclusively. Acceptable for a single-note app.

### Paste from external sources
Strip pasted content to system font at the current user-selected size. Override `paste(_:)` in `PynnieTextView`: paste as normal, then enumerate the full range and replace all font attributes with `.systemFont(ofSize: currentFontSize)` while preserving bold/italic traits. This keeps formatting intentional — only shortcuts applied within Pynnie affect appearance.

### App Sandbox
Target direct distribution (notarized DMG). No App Store sandbox restrictions.

---

## 12. Build & Distribution

| Aspect         | Choice                                    |
|----------------|-------------------------------------------|
| Signing        | Developer ID (direct distribution)        |
| Notarization   | Yes — required for Gatekeeper             |
| Distribution   | `.dmg` via GitHub Releases or website     |
| Min macOS      | 14.0 Sonoma                               |
| Architecture   | Universal Binary (ARM64 + x86_64)         |

---
