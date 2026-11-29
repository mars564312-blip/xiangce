import SwiftUI

/// 卡片整理主界面（Slidebox 式交互）
/// - 上滑删除 / 下滑收藏 / 左滑跳过 / 右滑回看
/// - 底部相册快捷栏：点一下即归类当前照片
/// - 顶部撤销按钮：撤销最近一步操作
struct DeckScreen: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    @State private var currentIndex = 0
    @State private var selectedAlbumID: String?
    @State private var showingAlbumPicker = false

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
        .navigationTitle("整理")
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
    }

    // MARK: - 顶部信息栏

    private var header: some View {
        HStack {
            Text("\(max(0, pendingImages.count - currentIndex)) 张待整理")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            if let label = viewModel.lastActionLabel, viewModel.canUndo {
                Button {
                    Task { await viewModel.undo() }
                } label: {
                    Label("撤销\(label)", systemImage: "arrow.uturn.backward")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    // MARK: - 卡片区

    private var cardStack: some View {
        Group {
            if let image = currentImage {
                SwipeablePhotoCard(
                    image: image,
                    isFavorite: viewModel.isFavorite(image)
                ) { action in
                    handle(action, for: image)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)

                // 页指示
                Text("\(currentIndex + 1) / \(pendingImages.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ContentUnavailableView(
                    "没有待整理的照片",
                    systemImage: "checkmark.circle",
                    description: Text("上下滑动整理，点底部相册归类")
                )
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - 底部相册快捷栏（Slidebox 招牌：点相册即归类）

    private var albumQuickBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("点相册归类")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    showingAlbumPicker = true
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.title3)
                }
            }
            .padding(.horizontal)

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
                            HStack(spacing: 6) {
                                if let color = album.color {
                                    Circle().fill(Color(argb: color)).frame(width: 10, height: 10)
                                } else if let emoji = album.emoji {
                                    Text(emoji)
                                }
                                Text(album.name)
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(.regularMaterial, in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
        .background(.bar)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 0) }
    }

    // MARK: - 手势处理

    private func handle(_ action: SwipeablePhotoCard.SwipeAction, for image: ImageFile) {
        switch action {
        case .delete:
            Task {
                await viewModel.deleteImages([image.id])
                advance()
            }
        case .favorite:
            Task { await viewModel.toggleFavorite(image: image) }
        case .skip:
            advance()
        case .previous:
            currentIndex = max(0, currentIndex - 1)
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
