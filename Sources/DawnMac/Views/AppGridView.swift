import AppKit
import SwiftUI

struct AppGridView: View {
    @Bindable var store: LauncherStore
    var onEditItem: (LauncherItem) -> Void

    @State private var itemPendingTrash: LauncherItem?
    @State private var trashErrorItem: LauncherItem?
    @State private var trashErrorMessage: String = ""

    var body: some View {
        let items = store.visibleItems
        let preset = store.settings.iconSize

        Group {
            if items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: store.searchQuery.isEmpty ? "tray" : "magnifyingglass")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text(emptyTitle)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                    if !store.searchQuery.isEmpty {
                        Text("试试用拼音首字母、中文别名，或者点右上角重新扫描应用")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    } else if store.selection == .uncategorized {
                        Button("一键智能归类未分类应用") {
                            store.runSmartAutoCategorize(onlyUncategorized: true)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [
                            GridItem(.adaptive(minimum: preset.cellWidth, maximum: preset.cellWidth + 20), spacing: 10)
                        ],
                        spacing: 12
                    ) {
                        ForEach(items) { item in
                            AppItemCard(
                                item: item,
                                store: store,
                                preset: preset,
                                onEdit: { onEditItem(item) },
                                onRequestTrash: { itemPendingTrash = $0 }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
            }
        }
        .alert(
            "移到废纸篓？",
            isPresented: Binding(
                get: { itemPendingTrash != nil },
                set: { if !$0 { itemPendingTrash = nil } }
            ),
            presenting: itemPendingTrash
        ) { target in
            Button("移到废纸篓", role: .destructive) {
                do {
                    try store.moveAppToTrash(target)
                } catch {
                    trashErrorItem = target
                    trashErrorMessage = error.localizedDescription
                }
                itemPendingTrash = nil
            }
            Button("取消", role: .cancel) {
                itemPendingTrash = nil
            }
        } message: { target in
            Text("确定要把“\(target.name)”移到废纸篓吗？\n路径：\(target.path)")
        }
        .alert(
            "无法直接移到废纸篓",
            isPresented: Binding(
                get: { trashErrorItem != nil },
                set: { if !$0 { trashErrorItem = nil } }
            ),
            presenting: trashErrorItem
        ) { target in
            Button("在访达中显示") {
                store.revealInFinder(target)
                trashErrorItem = nil
            }
            Button("好", role: .cancel) {
                trashErrorItem = nil
            }
        } message: { _ in
            Text("系统权限限制（可能需要管理员密码）：\(trashErrorMessage)")
        }
    }

    private var emptyTitle: String {
        if !store.searchQuery.isEmpty {
            return "没有找到匹配 “\(store.searchQuery)” 的项目"
        }
        switch store.selection {
        case .all: return "暂无可显示的应用"
        case .uncategorized: return "所有应用都已分类完成"
        case .frequent: return "还没有最近使用记录，点击任意应用即可记录"
        case .category: return "这个分类还是空的，从“全部应用”拖几个图标进来吧"
        }
    }
}

private struct AppItemCard: View {
    let item: LauncherItem
    @Bindable var store: LauncherStore
    let preset: IconSizePreset
    let onEdit: () -> Void
    let onRequestTrash: (LauncherItem) -> Void

    @State private var isHovered = false
    @State private var isDropTargeted = false

    var body: some View {
        Button {
            store.launch(item)
        } label: {
            VStack(spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    Image(nsImage: IconCache.shared.icon(for: item))
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: preset.iconDimension, height: preset.iconDimension)
                        .scaleEffect(isHovered ? 1.06 : 1.0)
                        .animation(.easeOut(duration: 0.14), value: isHovered)

                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(4)
                            .background(Circle().fill(Color.orange))
                            .offset(x: 4, y: -4)
                    }
                }

                VStack(spacing: 2) {
                    Text(primaryLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(item.isHidden ? .secondary : .primary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if store.settings.showSecondaryName, let secondary = secondaryLabel {
                        Text(secondary)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 6)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isDropTargeted ? 1.5 : 1)
            )
            .opacity(item.isHidden ? 0.55 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(tooltipText)
        .onHover { hovering in
            isHovered = hovering
        }
        .draggable(item.id)
        .dropDestination(for: String.self) { droppedIDs, _ in
            guard let draggedID = droppedIDs.first, draggedID != item.id else { return false }
            store.reorderItem(draggedID: draggedID, targetID: item.id)
            return true
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .contextMenu {
            Button("打开") {
                store.launch(item)
            }
            Button("编辑别名与备注…") {
                onEdit()
            }
            Button(item.isPinned ? "取消置顶" : "置顶到此分组") {
                store.togglePinned(item.id)
            }

            Divider()

            Menu("剪切到分类") {
                ForEach(store.topLevelCategories) { category in
                    let isIn = item.categoryIDs.contains(category.id)
                    Button {
                        store.assignItem(item.id, toCategory: category.id, additive: false)
                    } label: {
                        if isIn {
                            Label(category.name, systemImage: "checkmark")
                        } else {
                            Text(category.name)
                        }
                    }

                    ForEach(store.subcategories(of: category.id)) { sub in
                        let isSubIn = item.categoryIDs.contains(sub.id)
                        Button {
                            store.assignItem(item.id, toCategory: sub.id, additive: false)
                        } label: {
                            if isSubIn {
                                Label("    ↳ \(sub.name)", systemImage: "checkmark")
                            } else {
                                Text("    ↳ \(sub.name)")
                            }
                        }
                    }
                }
            }

            if case .category(let currentCatID) = store.selection {
                Button("从此分类移出") {
                    store.removeItem(item.id, fromCategory: currentCatID)
                }
            }

            if item.kind != .url {
                Button("在访达中显示") {
                    store.revealInFinder(item)
                }
            }

            Divider()

            Button(item.isHidden ? "取消隐藏" : "从面板中隐藏") {
                store.toggleHidden(item.id)
            }

            if item.kind != .app {
                Button("删除此自定义项目", role: .destructive) {
                    store.deleteCustomItem(item.id)
                }
            } else if store.canMoveToTrash(item) {
                Button("移到废纸篓（删除应用）…", role: .destructive) {
                    onRequestTrash(item)
                }
            }
        }
    }

    private var primaryLabel: String {
        if store.settings.preferAliasDisplay {
            return item.displayTitle
        }
        return item.localizedName.isEmpty ? item.name : item.localizedName
    }

    private var secondaryLabel: String? {
        if store.settings.preferAliasDisplay {
            return item.secondaryTitle
        }
        let trimmedAlias = item.alias.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedAlias.isEmpty ? nil : trimmedAlias
    }

    private var tooltipText: String {
        var parts = [item.name]
        if !item.alias.isEmpty { parts.append("别名：\(item.alias)") }
        if !item.notes.isEmpty { parts.append("备注：\(item.notes)") }
        parts.append(item.path)
        return parts.joined(separator: "\n")
    }

    private var cardBackground: Color {
        if isDropTargeted {
            return Color.accentColor.opacity(0.18)
        }
        if isHovered {
            return Color.primary.opacity(0.09)
        }
        return Color.primary.opacity(0.025)
    }

    private var borderColor: Color {
        if isDropTargeted {
            return Color.accentColor
        }
        if isHovered {
            return Color.primary.opacity(0.14)
        }
        return Color.clear
    }
}
