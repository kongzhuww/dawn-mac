import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum CategorySheetMode: Identifiable {
    case createTopLevel
    case createSubcategory(parent: LauncherCategory)
    case edit(LauncherCategory)

    var id: String {
        switch self {
        case .createTopLevel: return "createTopLevel"
        case .createSubcategory(let parent): return "createSub-\(parent.id.uuidString)"
        case .edit(let cat): return "edit-\(cat.id.uuidString)"
        }
    }
}

struct MainContentView: View {
    @Bindable var store: LauncherStore
    var onRequestHide: () -> Void

    @FocusState private var isSearchFocused: Bool
    @State private var editingItem: LauncherItem?
    @State private var categorySheetMode: CategorySheetMode?
    @State private var isPresentingAddURL = false
    @State private var isPresentingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            Divider().opacity(0.35)

            HStack(spacing: 0) {
                SidebarView(
                    store: store,
                    onAddCategory: { categorySheetMode = .createTopLevel },
                    onAddSubcategory: { parent in categorySheetMode = .createSubcategory(parent: parent) },
                    onEditCategory: { category in categorySheetMode = .edit(category) }
                )

                Divider().opacity(0.35)

                VStack(spacing: 0) {
                    subHeaderBar
                    AppGridView(store: store) { item in
                        editingItem = item
                    }
                }
            }
        }
        .onAppear {
            isSearchFocused = true
        }
        .onExitCommand {
            if !store.searchQuery.isEmpty {
                store.searchQuery = ""
            } else {
                onRequestHide()
            }
        }
        .sheet(item: $editingItem) { item in
            EditItemSheet(item: item, store: store)
        }
        .sheet(item: $categorySheetMode) { mode in
            switch mode {
            case .createTopLevel:
                CategoryEditorSheet(existing: nil, initialParentID: nil, store: store)
            case .createSubcategory(let parent):
                CategoryEditorSheet(existing: nil, initialParentID: parent.id, store: store)
            case .edit(let category):
                CategoryEditorSheet(existing: category, initialParentID: category.parentID, store: store)
            }
        }
        .sheet(isPresented: $isPresentingAddURL) {
            AddURLSheet(store: store)
        }
        .sheet(isPresented: $isPresentingSettings) {
            SettingsSheet(store: store)
        }
    }

    private var topToolbar: some View {
        HStack(spacing: 10) {
            // Leave breathing room on the left for macOS traffic lights
            Spacer().frame(width: 64)

            // Search Bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)

                TextField("搜索应用名、中文别名、拼音首字母、备注…", text: $store.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($isSearchFocused)
                    .onSubmit {
                        if let first = store.visibleItems.first {
                            store.launch(first)
                        }
                    }

                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.07))
            )

            // Add custom folder / URL menu
            Menu {
                Button {
                    pickFolderToAdd()
                } label: {
                    Label("添加本地文件夹…", systemImage: "folder.badge.plus")
                }

                Button {
                    isPresentingAddURL = true
                } label: {
                    Label("添加常用网址…", systemImage: "globe")
                }

                Divider()

                Button {
                    store.runSmartAutoCategorize(onlyUncategorized: true)
                } label: {
                    Label("智能归类未分类应用", systemImage: "wand.and.stars")
                }
            } label: {
                Image(systemName: "plus.circle")
                    .font(.system(size: 15))
                    .frame(width: 28, height: 28)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("添加文件夹 / 网址 / 智能归类")

            // Icon size cycle button
            Button {
                let all = IconSizePreset.allCases
                if let idx = all.firstIndex(of: store.settings.iconSize) {
                    store.settings.iconSize = all[(idx + 1) % all.count]
                    store.saveState()
                }
            } label: {
                Image(systemName: "square.grid.3x3")
                    .font(.system(size: 14))
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            .help("切换图标大小（当前：\(store.settings.iconSize.label)）")

            // Pin window button
            Button {
                store.isWindowPinned.toggle()
            } label: {
                Image(systemName: store.isWindowPinned ? "pin.fill" : "pin")
                    .font(.system(size: 13))
                    .foregroundStyle(store.isWindowPinned ? .orange : .primary)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(store.isWindowPinned ? Color.orange.opacity(0.16) : Color.primary.opacity(0.06))
                    )
            }
            .buttonStyle(.plain)
            .help(store.isWindowPinned ? "已固定窗口（不会自动隐藏）" : "固定窗口（整理图标时建议开启）")

            // Rescan button
            Button {
                store.rescanApps()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13))
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            .help("重新扫描本机应用")

            // Settings button
            Button {
                isPresentingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14))
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            .help("设置（快捷键：\(store.settings.hotkey.displayName)）")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var subHeaderBar: some View {
        HStack {
            Text(store.currentHeaderTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("· \(store.visibleItems.count) 项")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)

            Spacer()

            Toggle("显示已隐藏", isOn: $store.showHiddenItems)
                .toggleStyle(.checkbox)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Text("快捷键 \(store.settings.hotkey.displayName)")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.leading, 8)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }

    private func pickFolderToAdd() {
        let wasPinned = store.isWindowPinned
        store.isWindowPinned = true
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = false
        openPanel.canChooseDirectories = true
        openPanel.allowsMultipleSelection = false
        openPanel.prompt = "添加到 DawnMac"
        if openPanel.runModal() == .OK, let url = openPanel.url {
            var targetCategory: UUID?
            if case .category(let id) = store.selection {
                targetCategory = id
            }
            store.addCustomFolder(url: url, categoryID: targetCategory)
        }
        store.isWindowPinned = wasPinned
    }
}
