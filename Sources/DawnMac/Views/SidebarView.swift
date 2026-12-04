import SwiftUI

struct SidebarView: View {
    @Bindable var store: LauncherStore
    var onAddCategory: () -> Void
    var onAddSubcategory: (LauncherCategory) -> Void
    var onEditCategory: (LauncherCategory) -> Void

    @State private var targetedCategoryID: UUID?
    @State private var collapsedParentIDs: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            // Built-in smart views
            VStack(spacing: 3) {
                SidebarRow(
                    title: "全部应用",
                    symbol: "square.grid.2x2.fill",
                    color: .blue,
                    count: store.count(for: .all),
                    isSelected: store.selection == .all && store.searchQuery.isEmpty
                ) {
                    store.searchQuery = ""
                    store.selection = .all
                }

                SidebarRow(
                    title: "未分类",
                    symbol: "tray.fill",
                    color: .orange,
                    count: store.count(for: .uncategorized),
                    isSelected: store.selection == .uncategorized && store.searchQuery.isEmpty
                ) {
                    store.searchQuery = ""
                    store.selection = .uncategorized
                }

                SidebarRow(
                    title: "最近常用",
                    symbol: "clock.fill",
                    color: .purple,
                    count: store.count(for: .frequent),
                    isSelected: store.selection == .frequent && store.searchQuery.isEmpty
                ) {
                    store.searchQuery = ""
                    store.selection = .frequent
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)

            Divider()
                .opacity(0.35)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

            // Custom categories header
            HStack {
                Text("自定义分类")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onAddCategory) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .help("新建一级分类")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)

            // Categories tree
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(store.topLevelCategories) { category in
                        let children = store.subcategories(of: category.id)
                        let isExpanded = !collapsedParentIDs.contains(category.id)

                        SidebarRow(
                            title: category.name,
                            symbol: category.symbolName,
                            color: category.swiftUIColor,
                            count: store.count(for: .category(category.id)),
                            isSelected: store.selection == .category(category.id) && store.searchQuery.isEmpty,
                            isDropTargeted: targetedCategoryID == category.id,
                            hasChildren: !children.isEmpty,
                            isExpanded: isExpanded,
                            onToggleExpand: {
                                if isExpanded {
                                    collapsedParentIDs.insert(category.id)
                                } else {
                                    collapsedParentIDs.remove(category.id)
                                }
                            }
                        ) {
                            store.searchQuery = ""
                            store.selection = .category(category.id)
                        }
                        .dropDestination(for: String.self) { droppedIDs, _ in
                            guard let itemID = droppedIDs.first else { return false }
                            store.assignItem(itemID, toCategory: category.id, additive: false)
                            return true
                        } isTargeted: { targeted in
                            targetedCategoryID = targeted ? category.id : (targetedCategoryID == category.id ? nil : targetedCategoryID)
                        }
                        .contextMenu {
                            Button("新建子分类…") {
                                collapsedParentIDs.remove(category.id)
                                onAddSubcategory(category)
                            }
                            Button("编辑分类…") {
                                onEditCategory(category)
                            }
                            Divider()
                            Button("删除分类", role: .destructive) {
                                store.deleteCategory(id: category.id)
                            }
                        }

                        if isExpanded {
                            ForEach(children) { child in
                                SidebarRow(
                                    title: child.name,
                                    symbol: child.symbolName,
                                    color: child.swiftUIColor,
                                    count: store.count(for: .category(child.id)),
                                    isSelected: store.selection == .category(child.id) && store.searchQuery.isEmpty,
                                    isDropTargeted: targetedCategoryID == child.id,
                                    isChild: true
                                ) {
                                    store.searchQuery = ""
                                    store.selection = .category(child.id)
                                }
                                .dropDestination(for: String.self) { droppedIDs, _ in
                                    guard let itemID = droppedIDs.first else { return false }
                                    store.assignItem(itemID, toCategory: child.id, additive: false)
                                    return true
                                } isTargeted: { targeted in
                                    targetedCategoryID = targeted ? child.id : (targetedCategoryID == child.id ? nil : targetedCategoryID)
                                }
                                .contextMenu {
                                    Button("编辑子分类…") {
                                        onEditCategory(child)
                                    }
                                    Divider()
                                    Button("删除子分类", role: .destructive) {
                                        store.deleteCategory(id: child.id)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }

            Spacer(minLength: 0)

            // Footer hint
            HStack(spacing: 6) {
                Image(systemName: "hand.draw")
                    .font(.system(size: 11))
                Text("右键分类可建子分类 · 拖拽即可归类")
                    .font(.system(size: 10.5))
                    .lineLimit(1)
            }
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(width: 210)
        .background(Color.primary.opacity(0.03))
    }
}

private struct SidebarRow: View {
    let title: String
    let symbol: String
    let color: Color
    let count: Int
    let isSelected: Bool
    var isDropTargeted: Bool = false
    var isChild: Bool = false
    var hasChildren: Bool = false
    var isExpanded: Bool = true
    var onToggleExpand: (() -> Void)? = nil
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if isChild {
                    Spacer().frame(width: 14)
                } else if hasChildren {
                    Button {
                        onToggleExpand?()
                    } label: {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 14, height: 18)
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer().frame(width: 14)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: isChild ? 5 : 6, style: .continuous)
                        .fill(color.opacity(isSelected ? 0.95 : 0.18))
                        .frame(width: isChild ? 20 : 23, height: isChild ? 20 : 23)
                    Image(systemName: symbol)
                        .font(.system(size: isChild ? 10 : 11.5, weight: .semibold))
                        .foregroundStyle(isSelected ? .white : color)
                }

                Text(title)
                    .font(.system(size: isChild ? 12.5 : 13, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .foregroundStyle(Color.primary.opacity(isSelected ? 1.0 : 0.88))

                Spacer(minLength: 4)

                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(Color.primary.opacity(isSelected ? 0.12 : 0.06))
                        )
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, isChild ? 5 : 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isDropTargeted ? color : Color.clear, lineWidth: 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private var backgroundColor: Color {
        if isDropTargeted {
            return color.opacity(0.22)
        }
        if isSelected {
            return Color.primary.opacity(0.11)
        }
        if isHovered {
            return Color.primary.opacity(0.05)
        }
        return .clear
    }
}
