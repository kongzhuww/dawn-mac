import AppKit
import Foundation

@MainActor
final class IconCache {
    static let shared = IconCache()
    private var cache: [String: NSImage] = [:]

    func icon(for item: LauncherItem) -> NSImage {
        let key = "\(item.kind.rawValue)::\(item.path)"
        if let cached = cache[key] {
            return cached
        }

        let image: NSImage
        switch item.kind {
        case .app, .folder:
            if FileManager.default.fileExists(atPath: item.path) {
                image = NSWorkspace.shared.icon(forFile: item.path)
            } else {
                image = NSImage(systemSymbolName: item.kind == .folder ? "folder.fill" : "app.dashed", accessibilityDescription: nil)
                    ?? NSImage()
            }
        case .url:
            let symbol = NSImage(systemSymbolName: "globe", accessibilityDescription: nil)
                ?? NSImage()
            image = symbol
        }

        image.size = NSSize(width: 128, height: 128)
        cache[key] = image
        return image
    }

    func invalidate(path: String) {
        cache = cache.filter { !$0.key.hasSuffix("::\(path)") }
    }
}
