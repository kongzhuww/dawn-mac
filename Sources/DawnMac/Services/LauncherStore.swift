import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class LauncherStore {
    var categories: [LauncherCategory] = []
    var items: [LauncherItem] = []
    var settings: LauncherSettings = LauncherSettings()

    var selection: SidebarSelection = .all
    var searchQuery: String = ""
    var isScanning: Bool = false
    var isWindowPinned: Bool = false
    var showHiddenItems: Bool = false

    // Callbacks wired by AppDelegate / PanelController
    var onAfterLaunch: (() -> Void)?
    var onHotkeyChanged: ((HotkeyPreset) -> Void)?

    private var folderMonitors: [DispatchSourceFileSystemObject] = []
    private var monitorDescriptors: [Int32] = []
    private var pendingRescanWorkItem: DispatchWorkItem?

    private var stateFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("DawnMac", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state.json")
    }

    var stateDirectoryURL: URL {
        stateFileURL.deletingLastPathComponent()
    }

    init() {
        loadState()
        rescanApps()
        startWatchingAppFolders()
    }

    // MARK: - Persistence

    func loadState() {
        if let data = try? Data(contentsOf: stateFileURL),
           let decoded = try? JSONDecoder().decode(PersistedLauncherState.self, from: data) {
            self.categories = decoded.categories.sorted { $0.sortOrder < $1.sortOrder }
            self.items = decoded.items
            self.settings = decoded.settings
        } else {
            self.categories = DefaultCategoriesFactory.starterCategories()
            self.items = []
            self.settings = LauncherSettings()
        }
    }

    func saveState() {
        let state = PersistedLauncherState(
            categories: categories,
            items: items,
            settings: settings
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(state) {
            try? data.write(to: stateFileURL, options: [.atomic])
        }
    }

    // MARK: - Scanning & Auto Categorization

    func rescanApps() {
        isScanning = true
        let includeSystem = settings.showAppleSystemApps
        let scanned = AppScanner.scanInstalledApps(includeSystemApps: includeSystem)

        var existingByID: [String: LauncherItem] = [:]
        for item in items {
            existingByID[item.id] = item
        }

        var merged: [LauncherItem] = []
        var nextOrder = (items.map(\.manualOrder).max() ?? -1) + 1

        // Keep custom folders and URLs
        for item in items where item.kind != .app {
            merged.append(item)
        }

        for app in scanned {
            if var existing = existingByID[app.id] {
                existing.name = app.name
                existing.localizedName = app.localizedName
                existing.path = app.path
                existing.bundleID = app.bundleID
                existing.appleCategory = app.appleCategory
                merged.append(existing)
            } else {
                var newItem = LauncherItem(
                    id: app.id,
                    kind: .app,
                    name: app.name,
                    localizedName: app.localizedName,
                    path: app.path,
                    bundleID: app.bundleID,
                    appleCategory: app.appleCategory,
                    alias: "",
                    notes: "",
                    tags: [],
                    categoryIDs: [],
                    isHidden: false,
                    isPinned: false,
                    launchCount: 0,
                    lastLaunchedAt: nil,
                    manualOrder: nextOrder
                )
                nextOrder += 1

                if settings.hasCompletedInitialAutoCategorize {
                    // For newly installed apps after initial setup, keep them in Uncategorized or leave unfiled so user notices them
                } else if let suggestedName = DefaultCategoriesFactory.suggestCategoryName(for: newItem),
                          let cat = categories.first(where: { $0.name == suggestedName }) {
                    newItem.categoryIDs = [cat.id]
                }

                merged.append(newItem)
            }
        }

        if !settings.hasCompletedInitialAutoCategorize {
            settings.hasCompletedInitialAutoCategorize = true
        }

        items = merged
        isScanning = false
        saveState()
    }

    func runSmartAutoCategorize(onlyUncategorized: Bool = true) {
        for idx in items.indices {
            if onlyUncategorized && !items[idx].categoryIDs.isEmpty {
                continue
            }
            if let suggestedName = DefaultCategoriesFactory.suggestCategoryName(for: items[idx]),
               let cat = categories.first(where: { $0.name == suggestedName }) {
                if !items[idx].categoryIDs.contains(cat.id) {
                    items[idx].categoryIDs.append(cat.id)
                }
            }
        }
        saveState()
    }

    // MARK: - Filtering & Search

    var visibleItems: [LauncherItem] {
        let base = items.filter { showHiddenItems || !$0.isHidden }

        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedQuery.isEmpty {
            return base
                .filter { item in
                    var candidates = [item.name, item.localizedName, item.alias, item.notes, item.bundleID ?? ""]
                    candidates.append(contentsOf: item.tags)
                    return PinyinHelper.matches(query: trimmedQuery, candidates: candidates)
                }
                .sorted { lhs, rhs in
                    if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
                    if lhs.launchCount != rhs.launchCount { return lhs.launchCount > rhs.launchCount }
                    return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
                }
        }

        let filtered: [LauncherItem]
        switch selection {
        case .all:
            filtered = base
        case .uncategorized:
            filtered = base.filter { $0.categoryIDs.isEmpty }
        case .frequent:
            filtered = base
                .filter { $0.launchCount > 0 || $0.isPinned }
                .sorted {
                    if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
                    if $0.launchCount != $1.launchCount { return $0.launchCount > $1.launchCount }
                    return ($0.lastLaunchedAt ?? .distantPast) > ($1.lastLaunchedAt ?? .distantPast)
                }
            return filtered
        case .category(let catID):
            let ids = effectiveCategoryIDs(for: catID)
            filtered = base.filter { item in
                item.categoryIDs.contains { ids.contains($0) }
            }
        }

        return filtered.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            if lhs.manualOrder != rhs.manualOrder { return lhs.manualOrder < rhs.manualOrder }
            return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
        }
    }

    func count(for selection: SidebarSelection) -> Int {
        let base = items.filter { showHiddenItems || !$0.isHidden }
        switch selection {
        case .all:
            return base.count
        case .uncategorized:
            return base.filter { $0.categoryIDs.isEmpty }.count
        case .frequent:
            return base.filter { $0.launchCount > 0 || $0.isPinned }.count
        case .category(let id):
            let ids = effectiveCategoryIDs(for: id)
            return base.filter { item in
                item.categoryIDs.contains { ids.contains($0) }
            }.count
        }
    }

    var currentHeaderTitle: String {
        if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "全局搜索 “\(searchQuery)”"
        }
        switch selection {
        case .all:
            return "全部应用"
        case .uncategorized:
            return "未分类"
        case .frequent:
            return "最近常用"
        case .category(let id):
            guard let category = categories.first(where: { $0.id == id }) else {
                return "分类"
            }
            if let parentID = category.parentID,
               let parent = categories.first(where: { $0.id == parentID }) {
                return "\(parent.name) / \(category.name)"
            }
            return category.name
        }
    }

    var topLevelCategories: [LauncherCategory] {
        categories
            .filter { $0.parentID == nil }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    func subcategories(of parentID: UUID) -> [LauncherCategory] {
        categories
            .filter { $0.parentID == parentID }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private func effectiveCategoryIDs(for categoryID: UUID) -> Set<UUID> {
        var result: Set<UUID> = [categoryID]
        for child in categories where child.parentID == categoryID {
            result.insert(child.id)
        }
        return result
    }

    // MARK: - Actions

    func launch(_ item: LauncherItem) {
        switch item.kind {
        case .app, .folder:
            let url = URL(fileURLWithPath: item.path)
            NSWorkspace.shared.open(url)
        case .url:
            if let url = URL(string: item.path) {
                NSWorkspace.shared.open(url)
            }
        }

        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].launchCount += 1
            items[idx].lastLaunchedAt = Date()
            saveState()
        }

        if settings.hideOnLaunch && !isWindowPinned {
            onAfterLaunch?()
        }
    }

    func revealInFinder(_ item: LauncherItem) {
        guard item.kind != .url else { return }
        let url = URL(fileURLWithPath: item.path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func assignItem(_ itemID: String, toCategory categoryID: UUID, additive: Bool = false) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        if additive {
            if !items[idx].categoryIDs.contains(categoryID) {
                items[idx].categoryIDs.append(categoryID)
            }
        } else {
            items[idx].categoryIDs = [categoryID]
        }
        saveState()
    }

    func removeItem(_ itemID: String, fromCategory categoryID: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].categoryIDs.removeAll { $0 == categoryID }
        saveState()
    }

    func toggleHidden(_ itemID: String) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].isHidden.toggle()
        saveState()
    }

    func togglePinned(_ itemID: String) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].isPinned.toggle()
        saveState()
    }

    func updateItemCustomization(
        itemID: String,
        alias: String,
        notes: String,
        tags: [String],
        categoryIDs: [UUID],
        isPinned: Bool,
        isHidden: Bool
    ) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].alias = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].tags = tags
        items[idx].categoryIDs = categoryIDs
        items[idx].isPinned = isPinned
        items[idx].isHidden = isHidden
        saveState()
    }

    func deleteCustomItem(_ itemID: String) {
        items.removeAll { $0.id == itemID && $0.kind != .app }
        saveState()
    }

    func canMoveToTrash(_ item: LauncherItem) -> Bool {
        item.kind == .app && !item.path.hasPrefix("/System/")
    }

    func moveAppToTrash(_ item: LauncherItem) throws {
        let url = URL(fileURLWithPath: item.path)
        if FileManager.default.fileExists(atPath: item.path) {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        }
        IconCache.shared.invalidate(path: item.path)
        items.removeAll { $0.id == item.id }
        saveState()
    }

    func addCustomFolder(url: URL, alias: String = "", categoryID: UUID?) {
        let id = "folder:\(url.path)"
        if let idx = items.firstIndex(where: { $0.id == id }) {
            if let categoryID, !items[idx].categoryIDs.contains(categoryID) {
                items[idx].categoryIDs.append(categoryID)
            }
            saveState()
            return
        }
        let nextOrder = (items.map(\.manualOrder).max() ?? -1) + 1
        let item = LauncherItem(
            id: id,
            kind: .folder,
            name: url.lastPathComponent,
            localizedName: FileManager.default.displayName(atPath: url.path),
            path: url.path,
            bundleID: nil,
            appleCategory: nil,
            alias: alias,
            notes: "本地文件夹",
            tags: ["文件夹"],
            categoryIDs: categoryID.map { [$0] } ?? [],
            isHidden: false,
            isPinned: false,
            launchCount: 0,
            lastLaunchedAt: nil,
            manualOrder: nextOrder
        )
        items.append(item)
        saveState()
    }

    func addCustomURL(title: String, urlString: String, notes: String = "", categoryID: UUID?) {
        let normalized = urlString.hasPrefix("http://") || urlString.hasPrefix("https://")
            ? urlString
            : "https://\(urlString)"
        let id = "url:\(normalized):\(UUID().uuidString.prefix(6))"
        let nextOrder = (items.map(\.manualOrder).max() ?? -1) + 1
        let item = LauncherItem(
            id: id,
            kind: .url,
            name: title,
            localizedName: title,
            path: normalized,
            bundleID: nil,
            appleCategory: nil,
            alias: "",
            notes: notes.isEmpty ? normalized : notes,
            tags: ["网址"],
            categoryIDs: categoryID.map { [$0] } ?? [],
            isHidden: false,
            isPinned: false,
            launchCount: 0,
            lastLaunchedAt: nil,
            manualOrder: nextOrder
        )
        items.append(item)
        saveState()
    }

    func reorderItem(draggedID: String, targetID: String) {
        guard draggedID != targetID else { return }
        let currentVisible = visibleItems
        guard let fromIdx = currentVisible.firstIndex(where: { $0.id == draggedID }),
              let toIdx = currentVisible.firstIndex(where: { $0.id == targetID }) else {
            return
        }

        var reordered = currentVisible
        let moved = reordered.remove(at: fromIdx)
        reordered.insert(moved, at: toIdx)

        // Assign contiguous manualOrder values to the visible slice based on existing sorted slots
        let slots = currentVisible.map(\.manualOrder).sorted()
        for (offset, item) in reordered.enumerated() {
            if let masterIdx = items.firstIndex(where: { $0.id == item.id }) {
                items[masterIdx].manualOrder = slots.indices.contains(offset) ? slots[offset] : offset
            }
        }
        saveState()
    }

    // MARK: - Category CRUD

    func addCategory(name: String, symbolName: String, colorHex: String, parentID: UUID? = nil) {
        let nextOrder = (categories.map(\.sortOrder).max() ?? -1) + 1
        let category = LauncherCategory(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            symbolName: symbolName,
            colorHex: colorHex,
            sortOrder: nextOrder,
            parentID: parentID
        )
        categories.append(category)
        selection = .category(category.id)
        saveState()
    }

    func updateCategory(id: UUID, name: String, symbolName: String, colorHex: String, parentID: UUID? = nil) {
        guard let idx = categories.firstIndex(where: { $0.id == id }) else { return }
        categories[idx].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        categories[idx].symbolName = symbolName
        categories[idx].colorHex = colorHex

        // Prevent setting self as parent or demoting a category that already has children
        let hasChildren = categories.contains { $0.parentID == id }
        if !hasChildren && parentID != id {
            categories[idx].parentID = parentID
        }
        saveState()
    }

    func deleteCategory(id: UUID) {
        let removedIDs = effectiveCategoryIDs(for: id)
        categories.removeAll { removedIDs.contains($0.id) }
        for idx in items.indices {
            items[idx].categoryIDs.removeAll { removedIDs.contains($0) }
        }
        if case .category(let selectedID) = selection, removedIDs.contains(selectedID) {
            selection = .all
        }
        saveState()
    }

    func updateHotkey(_ preset: HotkeyPreset) {
        settings.hotkey = preset
        saveState()
        onHotkeyChanged?(preset)
    }

    // MARK: - Directory Watching

    private func startWatchingAppFolders() {
        let fm = FileManager.default
        let paths = [
            "/Applications",
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path
        ]

        for path in paths where fm.fileExists(atPath: path) {
            let fd = open(path, O_EVTONLY)
            guard fd >= 0 else { continue }
            monitorDescriptors.append(fd)

            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .rename, .delete],
                queue: .main
            )
            source.setEventHandler { [weak self] in
                Task { @MainActor [weak self] in
                    self?.scheduleDebouncedRescan()
                }
            }
            source.resume()
            folderMonitors.append(source)
        }
    }

    private func scheduleDebouncedRescan() {
        pendingRescanWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                self?.rescanApps()
            }
        }
        pendingRescanWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }
}
