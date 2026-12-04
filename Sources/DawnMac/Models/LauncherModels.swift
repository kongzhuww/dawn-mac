import Foundation
import SwiftUI

enum ItemKind: String, Codable, Sendable {
    case app
    case folder
    case url
}

enum IconSizePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case medium
    case large

    var id: String { rawValue }

    var label: String {
        switch self {
        case .small: return "小"
        case .medium: return "中"
        case .large: return "大"
        }
    }

    var iconDimension: CGFloat {
        switch self {
        case .small: return 44
        case .medium: return 58
        case .large: return 74
        }
    }

    var cellWidth: CGFloat {
        switch self {
        case .small: return 92
        case .medium: return 112
        case .large: return 134
        }
    }
}

enum HotkeyPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case optionD
    case optionSpace
    case controlSpace
    case commandShiftSpace

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .optionD: return "⌥ Option + D"
        case .optionSpace: return "⌥ Option + Space"
        case .controlSpace: return "⌃ Control + Space"
        case .commandShiftSpace: return "⌘ + ⇧ + Space"
        }
    }
}

enum SidebarSelection: Hashable, Sendable {
    case all
    case uncategorized
    case frequent
    case category(UUID)
}

struct LauncherCategory: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var symbolName: String
    var colorHex: String
    var sortOrder: Int
    var parentID: UUID?

    init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "folder.fill",
        colorHex: String = "#4F8EF7",
        sortOrder: Int = 0,
        parentID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.parentID = parentID
    }

    var swiftUIColor: Color {
        Color(hex: colorHex) ?? .accentColor
    }
}

struct LauncherItem: Identifiable, Codable, Hashable, Sendable {
    var id: String // bundleID or path/url key for stability across scans
    var kind: ItemKind
    var name: String
    var localizedName: String
    var path: String
    var bundleID: String?
    var appleCategory: String?

    // User customization
    var alias: String
    var notes: String
    var tags: [String]
    var categoryIDs: [UUID]
    var isHidden: Bool
    var isPinned: Bool
    var launchCount: Int
    var lastLaunchedAt: Date?
    var manualOrder: Int

    var displayTitle: String {
        let trimmedAlias = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAlias.isEmpty {
            return trimmedAlias
        }
        let trimmedLocal = localizedName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedLocal.isEmpty {
            return trimmedLocal
        }
        return name
    }

    var secondaryTitle: String? {
        let trimmedAlias = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAlias.isEmpty && trimmedAlias.caseInsensitiveCompare(name) != .orderedSame {
            return name
        }
        if !localizedName.isEmpty && localizedName.caseInsensitiveCompare(name) != .orderedSame {
            return name
        }
        return nil
    }
}

struct LauncherSettings: Codable, Sendable {
    var iconSize: IconSizePreset = .medium
    var hotkey: HotkeyPreset = .optionD
    var hideOnLaunch: Bool = true
    var hideOnDeactivate: Bool = true
    var showSecondaryName: Bool = true
    var preferAliasDisplay: Bool = true
    var showAppleSystemApps: Bool = false
    var hasCompletedInitialAutoCategorize: Bool = false
}

struct PersistedLauncherState: Codable, Sendable {
    var categories: [LauncherCategory]
    var items: [LauncherItem]
    var settings: LauncherSettings
}

extension Color {
    init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return nil
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
