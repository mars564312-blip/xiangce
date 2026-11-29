import SwiftUI

/// 卡片整理主界面（Slidebox 式交互 + 减法相册极简布局）
/// - 上滑 / 下滑：动作由设置里的「手势设置」决定（默认上滑删除、下滑收藏）
/// - 左滑跳过 / 右滑回看；底部相册栏点一下即归类
/// - 删除前是否二次确认由设置开关决定
/// - 每次进入按「整理任务」设置随机抽取指定张数
struct DeckScreen: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    @State private var currentIndex = 0
    @State private var selectedAlbumID: String?
    @State private var showingAlbumPicker = false
    @State private var showingUndoHistory = false
    @State private var pendingDeleteID: String?

    private var settings: SwipeSettings { viewModel.swipeSettings }

    /// 当前任务里的照片（按抽取顺序，且仍在照片库中）
    private var pendingImages: [ImageFile] {
        viewModel.taskImageIDs.compactMap { id in
            viewModel.images.first { $0.id == id }
        }
    }

    private var currentImage: ImageFile? {
        pendingImages[safe: currentIndex]
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            cardStack
            albumQuickBar
        }
        .appCanvas()
        .navigationTitle("整理")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("排序", selection: $viewModel.sortOrder) {
                        ForEach(SortOrder.allCases) { order in
                            Text(order.label).tag(order)
                        }
                    }
                    Divider()
                    Button {
                        viewModel.startNewTask()
                        currentIndex = 0
                    } label: {
                        Label("换一批", systemImage: "shuffle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingAlbumPicker) {
            AlbumPickerSheet(selectedID: $selectedAlbumID)
        }
        .sheet(isPresented: $showingUndoHistory) {
            UndoHistorySheet()
                .environmentObject(viewModel)
        }
        .task {
            await viewModel.load()
            if viewModel.taskImageIDs.isEmpty { viewModel.startNewTask() }
        }
        .onChange(of: pendingImages.count) { _, newCount in
            currentIndex = min(currentIndex, max(0, newCount - 1))
        }
        .onChange(of: selectedAlbumID) { _, newID in
            guard let newID,
                  let album = viewModel.albums.first(where: { $0.id == newID }),
                  let image = currentImage else { return }
            Task {
                await viewModel.addImages([image.id], to: album)
                advance()
            }
        }
        .alert("确认删除", isPresented: Binding(
            get: { pendingDeleteID != nil },
            set: { if !$0 { pendingDeleteID = nil } }
        )) {
            Button("取消", role: .cancel) { pendingDeleteID = nil }
            Button("删除", role: .destructive) {
                if let id = pendingDeleteID {
                    Task {
                        await viewModel.deleteImages([id])
                        advance()
                    }
                }
                pendingDeleteID = nil
            }
        } message: {
            Text("照片将移入「最近删除」，30 天内可在系统「照片」中恢复。")
        }
    }

    // MARK: - 顶部信息栏（进度 + 今日统计 + 撤销）
    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text("还剩 \(max(0, pendingImages.count - currentIndex)) 张")
                    .font(.system(.subheadline, design: .rounded).weight(.medium))
                    .foregroundStyle(AppTheme.ink)

                Spacer()

                HStack(spacing: 14) {
                    if viewModel.canUndo {
                        Button {
                            showingUndoHistory = true
                        } label: {
                            Label("撤销 \(viewModel.undoCount)", systemImage: "arrow.uturn.backward")
                                .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(AppTheme.clover)
                    }
                }
            }
            Text("今日 \(viewModel.todayCount) 张 · 本批 \(viewModel.taskSettings.batchSize) 张")
                .font(.caption2)
                .foregroundStyle(AppTheme.muted)
        }
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    // MARK: - 卡片区
    private var cardStack: some View {
        GeometryReader { geo in
            let side = min(geo.size.width - 48, geo.size.height - 8)
            VStack(spacing: 10) {
                if let image = currentImage {
                    SwipeablePhotoCard(
                        image: image,
                        isFavorite: viewModel.isFavorite(image),
                        upConfig: settings.up,
                        downConfig: settings.down
                    ) { action in
                        handle(action, for: image)
                    }
                    .frame(width: side, height: side)

                    Text("\(min(currentIndex + 1, pendingImages.count)) / \(pendingImages.count)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                } else {
                    VStack(spacing: 18) {
                        ContentUnavailableView(
                            "本批已整理完",
                            systemImage: "checkmark.circle",
                            description: Text("换一批继续，或去设置调整每批张数")
                        )
                        Button {
                            viewModel.startNewTask()
                            currentIndex = 0
                        } label: {
                            Label("换一批", systemImage: "shuffle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.cloverDeep)
                        .padding(.horizontal, 48)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    // MARK: - 底部相册快捷栏（点相册即归类）
    private var albumQuickBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("归类到")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.muted)
                Spacer()
                Button {
                    showingAlbumPicker = true
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.medium))
                }
                .foregroundStyle(AppTheme.clover)
            }
            .padding(.horizontal, 24)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(viewModel.albums.filter { !$0.isHidden }) { album in
                        Button {
                            guard let image = currentImage else { return }
                            Task {
                                await viewModel.addImages([image.id], to: album)
                                advance()
                            }
                        } label: {
                            HStack(spacing: 7) {
                                if let color = album.color {
                                    Circle().fill(Color(argb: color)).frame(width: 9, height: 9)
                                } else if let emoji = album.emoji {
                                    Text(emoji)
                                }
                                Text(album.name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(AppTheme.ink)
                            }
                            .padding(.horizontal, 15)
                            .padding(.vertical, 10)
                            .background(AppTheme.canvas, in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(AppTheme.clover.opacity(0.22), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 24)
            }
        }
        .padding(.vertical, 16)
        .background(.ultraThinMaterial)
    }

    // MARK: - 手势处理

    private func handle(_ action: SwipeablePhotoCard.SwipeAction, for image: ImageFile) {
        switch action {
        case .up:
            perform(settings.up, for: image)
        case .down:
            perform(settings.down, for: image)
        case .skip:
            advance()
        case .previous:
            currentIndex = max(0, currentIndex - 1)
        }
    }

    private func perform(_ config: SwipeActionConfig, for image: ImageFile) {
        if config.kind == .delete && settings.confirmBeforeDelete {
            pendingDeleteID = image.id
            return
        }
        Task {
            let shouldAdvance = await viewModel.applySwipeAction(config, to: image)
            if shouldAdvance { advance() }
        }
    }

    private func advance() {
        currentIndex = min(currentIndex + 1, max(0, pendingImages.count - 1))
    }
}

/// 撤销历史弹层：列出最近操作，可逐条撤销或一键撤销全部
private struct UndoHistorySheet: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.undoHistory.isEmpty {
                    ContentUnavailableView("暂无可撤销的操作", systemImage: "arrow.uturn.backward")
                } else {
                    List {
                        ForEach(Array(viewModel.undoHistory.enumerated()), id: \.offset) { index, label in
                            HStack(spacing: 12) {
                                Image(systemName: "\(index + 1).circle")
                                    .foregroundStyle(AppTheme.clover)
                                Text("撤销：\(label)")
                                    .foregroundStyle(AppTheme.ink)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Task { await viewModel.undo() }
                            }
                        }
                    }
                }
            }
            .appCanvas()
            .navigationTitle("撤销历史")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AppTheme.clover)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !viewModel.undoHistory.isEmpty {
                    Button("撤销全部 \(viewModel.undoCount) 步") {
                        Task {
                            for _ in 0..<viewModel.undoCount {
                                await viewModel.undo()
                            }
                            dismiss()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.cloverDeep)
                    .padding()
                }
            }
        }
        .tint(AppTheme.cloverDeep)
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
