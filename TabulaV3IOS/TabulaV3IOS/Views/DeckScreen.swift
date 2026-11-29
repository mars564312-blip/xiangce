import SwiftUI

/// 卡片整理主界面（Slidebox 式交互 + 减法相册极简布局）
/// - 上滑 / 下滑：动作由设置里的「手势设置」决定（默认上滑删除、下滑收藏）
/// - 左滑跳过 / 右滑回看；底部相册栏点一下即归类
/// - 删除前是否二次确认由设置开关决定
struct DeckScreen: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    @State private var currentIndex = 0
    @State private var selectedAlbumID: String?
    @State private var showingAlbumPicker = false
    @State private var pendingDeleteID: String?

    private var settings: SwipeSettings { viewModel.swipeSettings }

    private var pendingImages: [ImageFile] {
        // Android 靠路径前缀排除已归类照片；iOS 里用"是否属于相似组"作为待整理集合
        let groupedIDs = Set(viewModel.similarGroups.flatMap { $0.images.map(\.id) })
        return viewModel.images.filter { !groupedIDs.contains($0.id) }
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
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
        }
        .sheet(isPresented: $showingAlbumPicker) {
            AlbumPickerSheet(selectedID: $selectedAlbumID)
        }
        .task(id: viewModel.sortOrder) { await viewModel.load() }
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

    // MARK: - 顶部信息栏（极简：进度 + 撤销）
    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("还剩 \(max(0, pendingImages.count - currentIndex)) 张")
                .font(.system(.subheadline, design: .rounded).weight(.medium))
                .foregroundStyle(AppTheme.ink)

            Spacer()

            if let label = viewModel.lastActionLabel, viewModel.canUndo {
                Button {
                    Task { await viewModel.undo() }
                } label: {
                    Label("撤销\(label)", systemImage: "arrow.uturn.backward")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppTheme.clover)
            }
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

                    Text("\(currentIndex + 1) / \(pendingImages.count)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                } else {
                    ContentUnavailableView(
                        "都整理好了",
                        systemImage: "checkmark.circle",
                        description: Text("没有待整理的照片了")
                    )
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

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
