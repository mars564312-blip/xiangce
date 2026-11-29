import SwiftUI

/// 单张照片卡片：固定方形舞台 + 照片完整适配，横竖版手势区域一致
struct PhotoCardView: View {
    let image: ImageFile
    private let repository = PhotoLibraryRepository()
    @State private var thumbnail: UIImage?
    @State private var showInfo = true

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack(alignment: .bottomLeading) {
                // 固定方形舞台，位置稳定，手势区域不随图片比例漂移
                RoundedRectangle(cornerRadius: AppTheme.radius)
                    .fill(AppTheme.surface)

                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                        .frame(width: side, height: side)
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
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)   // 舞台在分配区域内居中
            .clipped()
            .shadow(color: AppTheme.ink.opacity(0.10), radius: 16, x: 0, y: 8)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { showInfo.toggle() } }
        }
        .task(id: image.assetIdentifier) {
            let px = UIScreen.main.bounds.width * UIScreen.main.scale
            let loaded = await repository.requestHighQualityImageAsync(
                for: image.assetIdentifier,
                targetSize: CGSize(width: px, height: px)
            )
            thumbnail = loaded
        }
    }
}
