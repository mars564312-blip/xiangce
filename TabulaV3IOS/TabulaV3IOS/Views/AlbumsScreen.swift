import SwiftUI

/// 图集列表（减法风格：大封面 + 充足留白）
struct AlbumsScreen: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var showingCreate = false
    @State private var newAlbumName = ""

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 150), spacing: 20)]
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, spacing: 24) {
                ForEach(viewModel.albums.filter { !$0.isHidden }) { album in
                    NavigationLink(value: album.id) {
                        AlbumTile(album: album)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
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
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(album.color.map { Color(argb: $0).opacity(0.18) } ?? AppTheme.clover.opacity(0.10))
                if let cover = album.coverAssetIdentifier {
                    ThumbnailView(identifier: cover)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(AppTheme.clover.opacity(0.6))
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(album.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.ink)
                    .lineLimit(1)
                Text("\(album.imageCount) 张")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
            }
        }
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
            else { Color.secondary.opacity(0.08) }
        }
        // id 绑定 identifier：cell 被复用加载下一张时会取消旧任务，避免错位
        .task(id: identifier) {
            let loaded = await repository.requestHighQualityImageAsync(
                for: identifier, targetSize: CGSize(width: 300, height: 300)
            )
            image = loaded
        }
    }
}
