import SwiftUI

/// 设置页（统一减法风格：分组卡片 + 四叶草品牌）
struct SettingsScreen: View {
    @EnvironmentObject private var permission: PhotoPermissionManager
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    @State private var editingDirection: SwipeDirection?

    enum SwipeDirection: String, Identifiable {
        case up, down
        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                // 品牌区
                VStack(spacing: 12) {
                    CloverMark(size: 64)
                    Text("Tabula 相册整理")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.ink)
                    Text("少一点杂乱，多一点回忆")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                // 整理统计
                VStack(spacing: 12) {
                    SectionTitle(text: "整理记录")
                    HStack(spacing: 0) {
                        statCell(value: "\(viewModel.todayCount)", label: "今日整理")
                        Divider().frame(height: 36)
                        statCell(value: "\(viewModel.stats.totalProcessed)", label: "累计整理")
                        Divider().frame(height: 36)
                        statCell(value: "\(viewModel.streak)", label: "连续天数")
                    }
                    .padding(.vertical, 16)
                    .surfaceCard()
                }

                // 整理
                VStack(spacing: 12) {
                    SectionTitle(text: "整理")
                    VStack(spacing: 0) {
                        NavigationLink {
                            SimilarGroupsView()
                        } label: {
                            settingRow(icon: "square.on.square.fill", title: "相似照片",
                                       value: "\(viewModel.similarGroups.count) 组", chevron: true)
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 36)

                        NavigationLink {
                            SmartCleanupView()
                        } label: {
                            settingRow(icon: "wand.and.stars", title: "智能清理",
                                       value: "截图 / 连拍 / 模糊", chevron: true)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                    .surfaceCard()
                }

                // 整理任务
                VStack(spacing: 12) {
                    SectionTitle(text: "整理任务")
                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            Image(systemName: "number")
                                .font(.body)
                                .foregroundStyle(AppTheme.clover)
                                .frame(width: 24)
                            Text("每批张数")
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.ink)
                            Spacer()
                            Picker("", selection: $viewModel.taskSettings.batchSize) {
                                ForEach(TaskSettings.batchOptions, id: \.self) { n in
                                    Text("\(n) 张").tag(n)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(AppTheme.clover)
                        }
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .padding(.vertical, 6)

                        Divider().padding(.leading, 36)

                        Toggle(isOn: $viewModel.taskSettings.randomOrder.animation()) {
                            HStack(spacing: 12) {
                                Image(systemName: "shuffle")
                                    .font(.body)
                                    .foregroundStyle(AppTheme.clover)
                                    .frame(width: 24)
                                Text("随机抽取")
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.ink)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .padding(14)
                    .surfaceCard()

                    Text("每次进入整理页会抽取设定张数的照片；关闭随机则按当前排序取前 N 张。整理页右上角可随时「换一批」。")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 手势设置
                VStack(spacing: 12) {
                    SectionTitle(text: "整理手势")
                    VStack(spacing: 0) {
                        Button {
                            editingDirection = .up
                        } label: {
                            settingRow(
                                icon: "arrow.up",
                                title: "上滑动作",
                                value: viewModel.swipeLabel(viewModel.swipeSettings.up),
                                chevron: true
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 36)

                        Button {
                            editingDirection = .down
                        } label: {
                            settingRow(
                                icon: "arrow.down",
                                title: "下滑动作",
                                value: viewModel.swipeLabel(viewModel.swipeSettings.down),
                                chevron: true
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 36)

                        Toggle(isOn: $viewModel.swipeSettings.confirmBeforeDelete.animation()) {
                            HStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.body)
                                    .foregroundStyle(AppTheme.clover)
                                    .frame(width: 24)
                                Text("删除前确认")
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.ink)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .padding(14)
                    .surfaceCard()

                    Text("上滑/下滑可设为删除、收藏、归类到相册、跳过或无操作；关闭确认后滑动删除即刻生效。")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 照片权限
                VStack(spacing: 12) {
                    SectionTitle(text: "照片权限")
                    VStack(spacing: 0) {
                        settingRow(
                            icon: permission.state.canReadPhotos ? "checkmark.shield.fill" : "shield.slash.fill",
                            title: "访问状态",
                            value: permission.state.canReadPhotos ? "已授权" : "未授权"
                        )
                        if permission.state == .limited {
                            Button("选择更多照片") { permission.presentLimitedLibraryPicker() }
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.clover)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 36)
                                .padding(.top, 8)
                        }
                    }
                    .padding(14)
                    .surfaceCard()
                }

                // 数据
                VStack(spacing: 12) {
                    SectionTitle(text: "数据")
                    VStack(spacing: 0) {
                        Button(role: .destructive) {
                            ImageHashCache.shared.removeAll()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "trash")
                                    .font(.body)
                                    .frame(width: 24)
                                Text("清除哈希缓存")
                                    .font(.subheadline)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                    .surfaceCard()
                }

                Text("Version 3.3.3")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
            }
            .padding(.horizontal, AppTheme.pad)
            .padding(.bottom, 32)
        }
        .appCanvas()
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $editingDirection) { direction in
            SwipeConfigSheet(direction: direction)
                .environmentObject(viewModel)
        }
    }

    private func statCell(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .foregroundStyle(AppTheme.ink)
            Text(label)
                .font(.caption2)
                .foregroundStyle(AppTheme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func settingRow(icon: String, title: String, value: String, chevron: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(AppTheme.clover)
                .frame(width: 24)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppTheme.ink)
            Spacer()
            if !value.isEmpty {
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.muted)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.muted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// 单个方向的手势配置弹层：选动作类型 + 归类时选相册
private struct SwipeConfigSheet: View {
    let direction: SettingsScreen.SwipeDirection
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @Environment(\.dismiss) private var dismiss

    private var binding: Binding<SwipeActionConfig> {
        switch direction {
        case .up: return $viewModel.swipeSettings.up
        case .down: return $viewModel.swipeSettings.down
        }
    }

    private var title: String { direction == .up ? "上滑动作" : "下滑动作" }
    private var icon: String { direction == .up ? "arrow.up" : "arrow.down" }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(SwipeActionConfig.Kind.allCases) { kind in
                        Button {
                            var updated = binding.wrappedValue
                            updated.kind = kind
                            if kind != .classify {
                                updated.albumID = nil
                                updated.albumName = nil
                            }
                            binding.wrappedValue = updated
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: kind.symbol)
                                    .frame(width: 24)
                                    .foregroundStyle(AppTheme.clover)
                                Text(kind.label)
                                    .foregroundStyle(AppTheme.ink)
                                Spacer()
                                if binding.wrappedValue.kind == kind {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppTheme.clover)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("滑动时执行")
                }

                if binding.wrappedValue.kind == .classify {
                    Section {
                        let albums = viewModel.albums.filter { !$0.isHidden }
                        if albums.isEmpty {
                            Text("还没有图集，请先在「图集」页新建")
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.muted)
                        } else {
                            ForEach(albums) { album in
                                Button {
                                    var updated = binding.wrappedValue
                                    updated.albumID = album.id
                                    updated.albumName = album.name
                                    binding.wrappedValue = updated
                                } label: {
                                    HStack(spacing: 12) {
                                        if let color = album.color {
                                            Circle().fill(Color(argb: color)).frame(width: 10, height: 10)
                                        } else {
                                            Image(systemName: "folder.fill")
                                                .foregroundStyle(AppTheme.clover)
                                                .frame(width: 10)
                                        }
                                        Text(album.name)
                                            .foregroundStyle(AppTheme.ink)
                                        Spacer()
                                        if binding.wrappedValue.albumID == album.id {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(AppTheme.clover)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } header: {
                        Text("归类到")
                    }
                }

                Section {
                    Text("默认：上滑删除、下滑收藏。归类动作需先选好目标相册，照片会直接归入其中。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.clover)
                }
            }
        }
        .tint(AppTheme.clover)
    }
}
