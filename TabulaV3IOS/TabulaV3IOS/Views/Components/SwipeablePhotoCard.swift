import SwiftUI

/// Slidebox 式滑动卡片：一张照片 + 四个方向手势
/// - 上滑：删除（进"最近删除"）
/// - 下滑：收藏 / 取消收藏
/// - 左滑：跳过（下一张）
/// - 右滑：回看（上一张）
/// 手势在拖动时显示方向提示与背景色，松手超过阈值才触发动作。
struct SwipeablePhotoCard: View {
    let image: ImageFile
    let isFavorite: Bool
    /// 手势回调；返回 false 表示不可执行（如右滑已是第一张）
    let onAction: (SwipeAction) -> Void

    @State private var drag: CGSize = .zero
    private let threshold: CGFloat = 90

    enum SwipeAction {
        case delete, favorite, skip, previous
    }

    private var progress: CGFloat {
        min(1, max(0, abs(drag.height) / threshold))
    }

    var body: some View {
        ZStack {
            backdrop
            PhotoCardView(image: image)
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 24)))
                .scaleEffect(1 - min(0.06, abs(drag.width) / 4000))
                .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.8), value: drag)
        }
        .gesture(
            DragGesture(minimumDistance: 30)
                .onChanged { value in
                    drag = value.translation
                }
                .onEnded { value in
                    let t = value.translation
                    let action: SwipeAction?
                    if abs(t.height) > abs(t.width) {
                        if t.height < -threshold {
                            action = .delete
                        } else if t.height > threshold {
                            action = .favorite
                        } else {
                            action = nil
                        }
                    } else {
                        if t.width < -threshold {
                            action = .skip
                        } else if t.width > threshold {
                            action = .previous
                        } else {
                            action = nil
                        }
                    }
                    if let action { onAction(action) }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        drag = .zero
                    }
                }
        )
    }

    @ViewBuilder
    private var backdrop: some View {
        if drag.height < -20 {
            RoundedRectangle(cornerRadius: AppTheme.radius)
                .fill(Color.red.opacity(0.16 + 0.34 * progress))
                .overlay(
                    VStack {
                        Label("删除", systemImage: "trash.fill")
                            .font(.headline)
                        Text("移入「最近删除」")
                            .font(.caption)
                        Spacer()
                    }
                    .padding(.top, 44)
                    .foregroundStyle(.red)
                )
        } else if drag.height > 20 {
            RoundedRectangle(cornerRadius: AppTheme.radius)
                .fill(Color.yellow.opacity(0.14 + 0.38 * progress))
                .overlay(
                    VStack {
                        Spacer()
                        Label(isFavorite ? "取消收藏" : "收藏", systemImage: isFavorite ? "star.slash.fill" : "star.fill")
                            .font(.headline)
                            .padding(.bottom, 44)
                    }
                    .foregroundStyle(.orange)
                )
        } else if drag.width < -20 {
            RoundedRectangle(cornerRadius: AppTheme.radius)
                .fill(AppTheme.clover.opacity(0.10 + 0.26 * min(1, abs(drag.width) / threshold)))
                .overlay(
                    HStack {
                        Spacer()
                        Label("跳过", systemImage: "forward.fill")
                            .font(.headline)
                            .padding(.trailing, 24)
                    }
                    .foregroundStyle(AppTheme.clover)
                )
        } else if drag.width > 20 {
            RoundedRectangle(cornerRadius: AppTheme.radius)
                .fill(Color.blue.opacity(0.10 + 0.26 * min(1, abs(drag.width) / threshold)))
                .overlay(
                    HStack {
                        Label("回看", systemImage: "backward.fill")
                            .font(.headline)
                            .padding(.leading, 24)
                        Spacer()
                    }
                    .foregroundStyle(.blue)
                )
        }
    }
}
