import AppKit
import SwiftUI

struct EditItemSheet: View {
    let item: LauncherItem
    @Bindable var store: LauncherStore
    @Environment(\.dismiss) private var dismiss

    @State private var alias: String
    @State private var notes: String
    @State private var tagsText: String
    @State private var selectedCategories: Set<UUID>
    @State private var isPinned: Bool
    @State private var isHidden: Bool

    init(item: LauncherItem, store: LauncherStore) {
        self.item = item
        self.store = store
        _alias = State(initialValue: item.alias)
        _notes = State(initialValue: item.notes)
        _tagsText = State(initialValue: item.tags.joined(separator: ", "))
        _selectedCategories = State(initialValue: Set(item.categoryIDs))
        _isPinned = State(initialValue: item.isPinned)
        _isHidden = State(initialValue: item.isHidden)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: IconCache.shared.icon(for: item))
                    .resizable()
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.headline)
                    Text(item.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Divider()

            Form {
                TextField("中文别名（如：衣架 / 截图工具）", text: $alias)
                TextField("用途备注（搜索时可被关键词和拼音匹配）", text: $notes)
                TextField("标签（用逗号分隔，如：截图, 照片）", text: $tagsText)
            }
            .formStyle(.grouped)

            VStack(alignment: .leading, spacing: 8) {
                Text("所属分类（可多选）")
                    .font(.subheadline.weight(.medium))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(flattenedCategories, id: \.id) { entry in
                        let category = entry.category
                        let selected = selectedCategories.contains(category.id)
                        Button {
                            if selected {
                                selectedCategories.remove(category.id)
                            } else {
                                selectedCategories.insert(category.id)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? category.swiftUIColor : .secondary)
                                Text(entry.isChild ? "↳ \(category.name)" : category.name)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .font(.system(size: 12))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(selected ? category.swiftUIColor.opacity(0.15) : Color.primary.opacity(0.05))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                Toggle("置顶显示", isOn: $isPinned)
                Spacer()
                Toggle("从面板隐藏", isOn: $isHidden)
            }
            .padding(.top, 4)

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("保存") {
                    let tags = tagsText
                        .split(whereSeparator: { $0 == "," || $0 == "，" })
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    store.updateItemCustomization(
                        itemID: item.id,
                        alias: alias,
                        notes: notes,
                        tags: tags,
                        categoryIDs: Array(selectedCategories),
                        isPinned: isPinned,
                        isHidden: isHidden
                    )
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private var flattenedCategories: [(id: UUID, category: LauncherCategory, isChild: Bool)] {
        var result: [(id: UUID, category: LauncherCategory, isChild: Bool)] = []
        for parent in store.topLevelCategories {
            result.append((parent.id, parent, false))
            for child in store.subcategories(of: parent.id) {
                result.append((child.id, child, true))
            }
        }
        return result
    }
}

struct CategoryEditorSheet: View {
    let existing: LauncherCategory?
    let initialParentID: UUID?
    @Bindable var store: LauncherStore
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var symbolName: String
    @State private var colorHex: String
    @State private var parentID: UUID?

    private let symbolOptions = [
        "folder.fill", "bolt.fill", "sparkles", "chevron.left.forwardslash.chevron.right",
        "paintbrush.fill", "bubble.left.and.bubble.right.fill", "wrench.and.screwdriver.fill",
        "gamecontroller.fill", "globe", "doc.text.fill", "star.fill", "tray.full.fill",
        "terminal.fill", "camera.fill", "music.note"
    ]

    private let colorOptions = [
        "#3B82F6", "#F59E0B", "#8B5CF6", "#EC4899", "#10B981", "#EF4444", "#06B6D4", "#64748B"
    ]

    init(existing: LauncherCategory?, initialParentID: UUID?, store: LauncherStore) {
        self.existing = existing
        self.initialParentID = initialParentID
        self.store = store
        _name = State(initialValue: existing?.name ?? "")
        _symbolName = State(initialValue: existing?.symbolName ?? "folder.fill")
        _colorHex = State(initialValue: existing?.colorHex ?? "#3B82F6")
        _parentID = State(initialValue: existing?.parentID ?? initialParentID)
    }

    private var canChooseParent: Bool {
        guard let existing else { return true }
        return store.subcategories(of: existing.id).isEmpty
    }

    private var availableParents: [LauncherCategory] {
        store.topLevelCategories.filter { $0.id != existing?.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(existing == nil ? (parentID == nil ? "新建一级分类" : "新建子分类") : "编辑分类")
                .font(.headline)

            TextField("分类名称（如：科研工具 / 常用网页）", text: $name)
                .textFieldStyle(.roundedBorder)

            if canChooseParent {
                Picker("所属父分类", selection: $parentID) {
                    Text("无（作为一级分类）").tag(UUID?.none)
                    ForEach(availableParents) { parent in
                        Text(parent.name).tag(UUID?.some(parent.id))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("图标")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 8), count: 8), spacing: 8) {
                    ForEach(symbolOptions, id: \.self) { sym in
                        Button {
                            symbolName = sym
                        } label: {
                            Image(systemName: sym)
                                .font(.system(size: 14))
                                .frame(width: 32, height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(symbolName == sym ? (Color(hex: colorHex) ?? .accentColor).opacity(0.22) : Color.primary.opacity(0.06))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(symbolName == sym ? (Color(hex: colorHex) ?? .accentColor) : .clear, lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("颜色")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(colorOptions, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex) ?? .blue)
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: colorHex == hex ? 2.5 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(existing == nil ? "创建" : "保存") {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    if let existing {
                        store.updateCategory(id: existing.id, name: trimmed, symbolName: symbolName, colorHex: colorHex, parentID: parentID)
                    } else {
                        store.addCategory(name: trimmed, symbolName: symbolName, colorHex: colorHex, parentID: parentID)
                    }
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 360)
    }
}

struct AddURLSheet: View {
    @Bindable var store: LauncherStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var urlString = ""
    @State private var notes = ""
    @State private var selectedCategoryID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("添加常用网址")
                .font(.headline)

            Form {
                TextField("名称（如：GitHub / 教务系统）", text: $title)
                TextField("网址（如：https://github.com）", text: $urlString)
                TextField("备注（可选）", text: $notes)

                Picker("放入分类", selection: $selectedCategoryID) {
                    Text("不指定（放入未分类）").tag(UUID?.none)
                    ForEach(store.topLevelCategories) { cat in
                        Text(cat.name).tag(UUID?.some(cat.id))
                        ForEach(store.subcategories(of: cat.id)) { sub in
                            Text("  ↳ \(sub.name)").tag(UUID?.some(sub.id))
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("添加") {
                    store.addCustomURL(title: title, urlString: urlString, notes: notes, categoryID: selectedCategoryID)
                    dismiss()
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || urlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 400)
        .onAppear {
            if case .category(let currentID) = store.selection {
                selectedCategoryID = currentID
            }
        }
    }
}

struct SettingsSheet: View {
    @Bindable var store: LauncherStore
    @Environment(\.dismiss) private var dismiss

    @State private var launchAtLogin = LaunchAtLoginService.isEnabled
    @State private var loginStatusText = LaunchAtLoginService.statusText
    @State private var loginErrorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("DawnMac 设置")
                .font(.headline)

            Form {
                Section("呼出与启动") {
                    Picker("全局快捷键", selection: Binding(
                        get: { store.settings.hotkey },
                        set: { store.updateHotkey($0) }
                    )) {
                        ForEach(HotkeyPreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }

                    Toggle("登录 Mac 时自动启动 DawnMac", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, newValue in
                            do {
                                try LaunchAtLoginService.setEnabled(newValue)
                                loginErrorMessage = nil
                            } catch {
                                launchAtLogin = LaunchAtLoginService.isEnabled
                                loginErrorMessage = error.localizedDescription
                            }
                            loginStatusText = LaunchAtLoginService.statusText
                        }

                    HStack {
                        Text(loginErrorMessage ?? loginStatusText)
                            .font(.caption)
                            .foregroundStyle(loginErrorMessage != nil ? .red : .secondary)
                        Spacer()
                        Button("系统登录项设置") {
                            LaunchAtLoginService.openLoginItemsSettings()
                        }
                        .font(.caption)
                    }

                    Toggle("点击应用启动后自动隐藏面板", isOn: Binding(
                        get: { store.settings.hideOnLaunch },
                        set: { store.settings.hideOnLaunch = $0; store.saveState() }
                    ))

                    Toggle("窗口失去焦点时自动隐藏", isOn: Binding(
                        get: { store.settings.hideOnDeactivate },
                        set: { store.settings.hideOnDeactivate = $0; store.saveState() }
                    ))
                }

                Section("显示与图标") {
                    Picker("图标大小", selection: Binding(
                        get: { store.settings.iconSize },
                        set: { store.settings.iconSize = $0; store.saveState() }
                    )) {
                        ForEach(IconSizePreset.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("优先显示自定义中文别名", isOn: Binding(
                        get: { store.settings.preferAliasDisplay },
                        set: { store.settings.preferAliasDisplay = $0; store.saveState() }
                    ))

                    Toggle("图标下方显示副标题（原英文名/别名）", isOn: Binding(
                        get: { store.settings.showSecondaryName },
                        set: { store.settings.showSecondaryName = $0; store.saveState() }
                    ))

                    Toggle("扫描 /System/Applications 系统自带应用", isOn: Binding(
                        get: { store.settings.showAppleSystemApps },
                        set: {
                            store.settings.showAppleSystemApps = $0
                            store.saveState()
                            store.rescanApps()
                        }
                    ))
                }

                Section("数据与整理") {
                    HStack {
                        Button("对未分类应用执行智能归类") {
                            store.runSmartAutoCategorize(onlyUncategorized: true)
                        }
                        Spacer()
                        Button("打开配置目录") {
                            NSWorkspace.shared.open(store.stateDirectoryURL)
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("完成") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
