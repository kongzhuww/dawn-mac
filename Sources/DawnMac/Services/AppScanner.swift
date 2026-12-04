import AppKit
import Foundation

struct ScannedAppInfo: Sendable {
    let id: String
    let name: String
    let localizedName: String
    let path: String
    let bundleID: String?
    let appleCategory: String?
}

enum AppScanner {
    static func scanInstalledApps(includeSystemApps: Bool) -> [ScannedAppInfo] {
        let fm = FileManager.default
        let homeApps = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")

        var searchRoots: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/Applications/Utilities", isDirectory: true),
            homeApps
        ]

        if includeSystemApps {
            searchRoots.append(URL(fileURLWithPath: "/System/Applications", isDirectory: true))
            searchRoots.append(URL(fileURLWithPath: "/System/Applications/Utilities", isDirectory: true))
        } else {
            // Always include a few essential system apps users open constantly
            searchRoots.append(URL(fileURLWithPath: "/System/Applications/Utilities", isDirectory: true))
        }

        var seenIDs = Set<String>()
        var results: [ScannedAppInfo] = []

        for root in searchRoots {
            guard fm.fileExists(atPath: root.path) else { continue }
            collectApps(in: root, depth: 0, maxDepth: 2, seenIDs: &seenIDs, results: &results)
        }

        return results.sorted {
            $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending
        }
    }

    private static func collectApps(
        in directory: URL,
        depth: Int,
        maxDepth: Int,
        seenIDs: inout Set<String>,
        results: inout [ScannedAppInfo]
    ) {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for url in children {
            let resolvedURL = url.resolvingSymlinksInPath()
            if resolvedURL.pathExtension.lowercased() == "app" {
                if let info = extractAppInfo(at: url) {
                    if !seenIDs.contains(info.id) {
                        seenIDs.insert(info.id)
                        results.append(info)
                    }
                }
                continue
            }

            if depth < maxDepth {
                let values = try? resolvedURL.resourceValues(forKeys: [.isDirectoryKey])
                if values?.isDirectory == true {
                    collectApps(
                        in: url,
                        depth: depth + 1,
                        maxDepth: maxDepth,
                        seenIDs: &seenIDs,
                        results: &results
                    )
                }
            }
        }
    }

    private static func extractAppInfo(at url: URL) -> ScannedAppInfo? {
        let bundle = Bundle(url: url)
        let infoDict = bundle?.infoDictionary
        let bundleID = bundle?.bundleIdentifier

        if bundleID == "com.dawnmac.DawnMac" {
            return nil
        }

        let rawFileName = url.deletingPathExtension().lastPathComponent
        let bundleName = (infoDict?["CFBundleDisplayName"] as? String)
            ?? (infoDict?["CFBundleName"] as? String)
            ?? rawFileName

        var localized = FileManager.default.displayName(atPath: url.path)
        if localized.lowercased().hasSuffix(".app") {
            localized = String(localized.dropLast(4))
        }
        if localized.isEmpty {
            localized = bundleName
        }

        let appleCategory = infoDict?["LSApplicationCategoryType"] as? String
        let stableID = bundleID.map { "bundle:\($0)" } ?? "path:\(url.path)"

        return ScannedAppInfo(
            id: stableID,
            name: rawFileName,
            localizedName: localized,
            path: url.path,
            bundleID: bundleID,
            appleCategory: appleCategory
        )
    }
}

enum DefaultCategoriesFactory {
    static func starterCategories() -> [LauncherCategory] {
        [
            LauncherCategory(name: "效率工具", symbolName: "bolt.fill", colorHex: "#F59E0B", sortOrder: 0),
            LauncherCategory(name: "开发编程", symbolName: "chevron.left.forwardslash.chevron.right", colorHex: "#3B82F6", sortOrder: 1),
            LauncherCategory(name: "AI 与助手", symbolName: "sparkles", colorHex: "#8B5CF6", sortOrder: 2),
            LauncherCategory(name: "设计影音", symbolName: "paintbrush.fill", colorHex: "#EC4899", sortOrder: 3),
            LauncherCategory(name: "社交沟通", symbolName: "bubble.left.and.bubble.right.fill", colorHex: "#10B981", sortOrder: 4),
            LauncherCategory(name: "系统实用", symbolName: "wrench.and.screwdriver.fill", colorHex: "#64748B", sortOrder: 5),
            LauncherCategory(name: "游戏娱乐", symbolName: "gamecontroller.fill", colorHex: "#EF4444", sortOrder: 6)
        ]
    }

    static func suggestCategoryName(for item: LauncherItem) -> String? {
        let haystack = "\(item.name) \(item.localizedName) \(item.bundleID ?? "") \(item.appleCategory ?? "")".lowercased()

        if haystack.contains("developer-tools") || haystack.contains("xcode") || haystack.contains("vscode")
            || haystack.contains("cursor") || haystack.contains("ghostty") || haystack.contains("termius")
            || haystack.contains("iterm") || haystack.contains("docker") || haystack.contains("orbstack")
            || haystack.contains("antigravity") || haystack.contains("codex") || haystack.contains("lceda")
            || haystack.contains("嘉立创") || haystack.contains("tcp viewer") {
            return "开发编程"
        }

        if haystack.contains("ai") || haystack.contains("claude") || haystack.contains("chatgpt")
            || haystack.contains("gemini") || haystack.contains("multica") {
            return "AI 与助手"
        }

        if haystack.contains("wechat") || haystack.contains("qq") || haystack.contains("slack")
            || haystack.contains("discord") || haystack.contains("telegram") || haystack.contains("mail")
            || haystack.contains("social-networking") {
            return "社交沟通"
        }

        if haystack.contains("games") || haystack.contains("steam") || haystack.contains("balatro")
            || haystack.contains("zomboid") || haystack.contains("barotrauma") || haystack.contains("dead cells")
            || haystack.contains("bazaar") || haystack.contains("饥荒") {
            return "游戏娱乐"
        }

        if haystack.contains("graphics-design") || haystack.contains("video") || haystack.contains("music")
            || haystack.contains("blender") || haystack.contains("figma") || haystack.contains("imovie")
            || haystack.contains("keynote") || haystack.contains("garageband") || haystack.contains("wallpaper")
            || haystack.contains("photoshop") {
            return "设计影音"
        }

        if haystack.contains("productivity") || haystack.contains("obsidian") || haystack.contains("notion")
            || haystack.contains("raycast") || haystack.contains("hapigo") || haystack.contains("tendedero")
            || haystack.contains("pages") || haystack.contains("numbers") || haystack.contains("案序")
            || haystack.contains("sandglass") || haystack.contains("open island") {
            return "效率工具"
        }

        if haystack.contains("utilities") || haystack.contains("keka") || haystack.contains("arcyip")
            || haystack.contains("arczip") || haystack.contains("stats") || haystack.contains("tailscale")
            || haystack.contains("clash") || haystack.contains("ice") || haystack.contains("mos")
            || haystack.contains("terminal") || haystack.contains("activity monitor") || haystack.contains("console")
            || haystack.contains("disk utility") || haystack.contains("screenshot") || haystack.contains("applite") {
            return "系统实用"
        }

        return nil
    }
}
