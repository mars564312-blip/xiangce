import SwiftUI

/// 单张照片卡片（减法风格：照片占满卡片，信息轻量浮于底部）
struct PhotoCardView: View {
    let image: ImageFile
    private let repository = PhotoLibraryRepository()
    @State private var thumbnail: UIImage?
    @State private var showInfo = true

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: AppTheme.radius)
                .fill(Color(uiColor: .secondarySystemBackground))

            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.radius))
            } else {
                ProgressView()
            }

            if showInfo {
                VStack(alignment: .leading, spacing: 3) {
                    Text(image.displayName)
                        .font(.caption.weight(.medium))
                    Text("\(image.actualWidth)×\(image.actualHeight)")
                        .font(.caption2)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: AppTheme.radiusSmall))
                .padding(14)
            }
        }
        .clipped()
        .shadow(color: .black.opacity(0.10), radius: 16, x: 0, y: 8)
        .onTapGesture { withAnimation { showInfo.toggle() } }
        .task(id: image.assetIdentifier) {
            // 接近全屏展示，按屏幕像素请求高清图，避免缩略图放大的糊感
            let side = UIScreen.main.bounds.width * UIScreen.main.scale
            let loaded = await repository.requestHighQualityImageAsync(
                for: image.assetIdentifier,
                targetSize: CGSize(width: side, height: side)
            )
            thumbnail = loaded
        }
    }
}
