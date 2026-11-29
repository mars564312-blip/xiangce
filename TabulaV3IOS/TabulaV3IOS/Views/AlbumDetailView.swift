import SwiftUI

/// 图集详情（留白网格）
struct AlbumDetailView: View {
    let album: Album
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var images: [ImageFile] = []

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    var body: some View {
        ScrollView {
            if images.isEmpty {
                ContentUnavailableView("图集为空", systemImage: "photo")
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(images) { image in
                        ThumbnailView(identifier: image.assetIdentifier)
                            .aspectRatio(1, contentMode: .fill)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(12)
            }
        }
        .appCanvas()
        .navigationTitle(album.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            images = await PhotoLibraryRepository().loadImages(in: album)
        }
    }
}
