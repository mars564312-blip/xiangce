import SwiftUI

/// 图集列表（统一减法风格：封面卡片 + 大留白 + 排序置顶）
struct AlbumsScreen: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var showingCreate = false
    @State private var newAlbumName = ""
    @State private var showingSort = false
    @State private var orderedIDs: [String] = []

    private var visibleAlbums: [Album] { viewModel.albums.filter { !$0.isHidden } }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 160), spacing: 18)]
    }

    var body: some View {
        Group {
            if visibleAlbums.isEmpty {
                ContentUnavailableView {
                    Label("还没有图集", systemImage: "square.grid.2x2")
                } description: {
                    Text("点右上角 + 新建一个图集，整理时即可一键归类")
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: gridColumns, spacing: 22) {
                        ForEach(visibleAlbums) { album in
                            NavigationLink(value: album.id) {
                                AlbumTile(album: album)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, AppTheme.pad)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
        }
        .appCanvas()
        .navigationTitle("图集")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: String.self) { albumID in
            if let album = viewModel.albums.first(where: { $0.id == albumID }) {
                AlbumDetailView(album: album)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingCreate = true
                    } label: {
                        Label("新建图集", systemImage: "plus")
                    }
                    Button {
                        orderedIDs = visibleAlbums.map(\.id)
                        showingSort = true
                    } label: {
                        Label("排序 / 置顶", systemImage: "arrow.up.arrow.down")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .foregroundStyle(AppTheme.clover)
            }
        }
        .alert("新建图集", isPresented: $showingCreate) {
            TextField("图集名称", text: $newAlbumName)
            Button("取消", role: .cancel) { newAlbumName = "" }
            Button("创建") {
                let name = newAlbumName.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    Task { await viewModel.createAlbum(name: name) }
                }
                newAlbumName = ""
            }
        }
        .sheet(isPresented: $showingSort) {
            AlbumSortSheet(orderedIDs: $orderedIDs) { ids in
                Task { await viewModel.reorderAlbums(ids: ids) }
            }
            .environmentObject(viewModel)
        }
    }
}

// MARK: - 图集封面卡片

private struct AlbumTile: View {
    let album: Album

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                AppTheme.surface
                if let cover = album.coverAssetIdentifier {
                    ThumbnailView(identifier: cover)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(AppTheme.clover.opacity(0.7))
                        Text("空图集")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.muted)
                    }
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(8)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(album.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(1)
                    Text("\(album.imageCount) 张照片")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.muted)
                }
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 13)
        }
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppTheme.ink.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

// MARK: - 排序 / 置顶弹层

private struct AlbumSortSheet: View {
    @Binding var orderedIDs: [String]
    let onSave: ([String]) -> Void
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @Environment(\.dismiss) private var dismiss

    private func name(for id: String) -> String {
        viewModel.albums.first { $0.id == id }?.name ?? "未命名"
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(orderedIDs, id: \.self) { id in
                    HStack(spacing: 12) {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(AppTheme.muted)
                        Text(name(for: id))
                            .foregroundStyle(AppTheme.ink)
                        Spacer()
                        Button {
                            if let index = orderedIDs.firstIndex(of: id), index > 0 {
                                orderedIDs.remove(at: index)
                                orderedIDs.insert(id, at: 0)
                            }
                        } label: {
                            Image(systemName: "pin")
                                .foregroundStyle(AppTheme.clover)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onMove { from, to in
                    orderedIDs.move(fromOffsets: from, toOffset: to)
                }
            }
            .navigationTitle("排序 / 置顶")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton().foregroundStyle(AppTheme.clover)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        onSave(orderedIDs)
                        dismiss()
                    }
                    .foregroundStyle(AppTheme.clover)
                }
            }
        }
        .tint(AppTheme.cloverDeep)
    }
}

/// 复用缩略图加载（图集封面 / 图集详情 / 相似照片网格共用）
struct ThumbnailView: View {
    let identifier: String
    private let repository = PhotoLibraryRepository()
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { AppTheme.surface }
        }
        .task(id: identifier) {
            let loaded = await repository.requestHighQualityImageAsync(
                for: identifier, targetSize: CGSize(width: 300, height: 300)
            )
            image = loaded
        }
    }
}
