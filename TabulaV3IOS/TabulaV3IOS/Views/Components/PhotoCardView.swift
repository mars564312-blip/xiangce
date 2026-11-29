import SwiftUI

/// 单张照片卡片（简化版 ImageCard）
struct PhotoCardView: View {
    let image: ImageFile
    private let repository = PhotoLibraryRepository()
    @State private var thumbnail: UIImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(uiColor: .secondarySystemBackground))

            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            } else {
                ProgressView()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(image.displayName)
                    .font(.caption.weight(.medium))
                Text("\(image.actualWidth)×\(image.actualHeight)")
                    .font(.caption2)
            }
            .padding(12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(12)
        }
        .task(id: image.assetIdentifier) {
            // 卡片接近全屏展示，按屏幕像素请求高清图，避免 300px 缩略图放大的糊感
            let side = UIScreen.main.bounds.width * UIScreen.main.scale
            let loaded = await repository.requestHighQualityImageAsync(
                for: image.assetIdentifier,
                targetSize: CGSize(width: side, height: side)
            )
            thumbnail = loaded
        }
    }
}
