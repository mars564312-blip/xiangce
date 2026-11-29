import SwiftUI

/// 图集列表（统一减法风格：封面卡片 + 大留白）
struct AlbumsScreen: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var showingCreate = false
    @State private var newAlbumName = ""

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 160), spacing: 18)]
    }

    var body: some View {
        Group {
            if viewModel.albums.filter({ !$0.isHidden }).isEmpty {
                ContentUnavailableView {
                    Label("还没有图集", systemImage: "square.grid.2x2")
                } description: {
                    Text("点右上角 + 新建一个图集，整理时即可一键归类")
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: gridColumns, spacing: 22) {
                        ForEach(viewModel.albums.filter { !$0.isHidden }) { album in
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
            Button { showingCreate = true } label: {
                Image(systemName: "plus")
            }
            .foregroundStyle(AppTheme.clover)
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
    }
}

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
