import AppKit

struct NotePersistence {

    private static var noteURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Pynnie/note.rtfd")
    }

    private static var containerURL: URL {
        noteURL.deletingLastPathComponent()
    }

    // MARK: - Load

    static func load() -> NSAttributedString {
        let url = noteURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            return NSAttributedString(string: "")
        }
        do {
            let data = try NSAttributedString(
                url: url,
                options: [.documentType: NSAttributedString.DocumentType.rtfd],
                documentAttributes: nil
            )
            return data
        } catch {
            return NSAttributedString(string: "")
        }
    }

    // MARK: - Save

    static func save(_ content: NSAttributedString) {
        let url = noteURL
        let container = containerURL

        // Ensure directory exists
        if !FileManager.default.fileExists(atPath: container.path) {
            try? FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
        }

        let range = NSRange(location: 0, length: content.length)
        guard let wrapper = content.rtfdFileWrapper(from: range, documentAttributes: [
            .documentType: NSAttributedString.DocumentType.rtfd
        ]) else { return }

        do {
            try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)
        } catch {
            // Silent failure — acceptable for a single-note app
        }
    }

    // MARK: - Ensure Container

    static func ensureContainer() {
        let container = containerURL
        if !FileManager.default.fileExists(atPath: container.path) {
            try? FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
        }
    }
}
