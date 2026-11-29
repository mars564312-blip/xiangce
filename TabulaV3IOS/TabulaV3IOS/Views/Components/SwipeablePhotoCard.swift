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
        // 归一化拖拽距离，用于提示透明度
        min(1, max(0, abs(drag.height) / threshold))
    }

    var body: some View {
        ZStack {
            // 底层：方向提示
            backdrop

            // 卡片本体
            PhotoCardView(image: image)
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 24)))
                .scaleEffect(1 - min(0.06, abs(drag.width) / 4000))
                .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.8), value: drag)
        }
        .gesture(
            DragGesture(minimumDistance: 30)
                .onChanged { value in
                    // 只响应水平位移的卡片倾斜；垂直也允许
                    drag = value.translation
                }
                .onEnded { value in
                    let t = value.translation
                    let action: SwipeAction?
                    if abs(t.height) > abs(t.width) {
                        // 垂直优先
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
                    if let action {
                        onAction(action)
                    }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        drag = .zero
                    }
                }
        )
    }

    @ViewBuilder
    private var backdrop: some View {
        if drag.height < -20 {
            // 上滑 → 删除
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.red.opacity(0.18 + 0.35 * progress))
                .overlay(
                    VStack {
                        Label("上滑删除", systemImage: "trash.fill")
                            .font(.headline)
                        Text("移入「最近删除」，30 天内可恢复")
                            .font(.caption)
                        Spacer()
                    }
                    .padding(.top, 40)
                    .foregroundStyle(.red)
                )
        } else if drag.height > 20 {
            // 下滑 → 收藏
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.yellow.opacity(0.15 + 0.4 * progress))
                .overlay(
                    VStack {
                        Spacer()
                        Label(isFavorite ? "下滑取消收藏" : "下滑收藏", systemImage: isFavorite ? "star.slash.fill" : "star.fill")
                            .font(.headline)
                            .padding(.bottom, 40)
                    }
                    .foregroundStyle(.orange)
                )
        } else if drag.width < -20 {
            // 左滑 → 跳过
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.blue.opacity(0.12 + 0.3 * min(1, abs(drag.width) / threshold)))
                .overlay(
                    HStack {
                        Spacer()
                        Label("跳过 →", systemImage: "forward.fill")
                            .font(.headline)
                            .padding(.trailing, 24)
                    }
                    .foregroundStyle(.blue)
                )
        } else if drag.width > 20 {
            // 右滑 → 回看
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.green.opacity(0.12 + 0.3 * min(1, abs(drag.width) / threshold)))
                .overlay(
                    HStack {
                        Label("← 回看", systemImage: "backward.fill")
                            .font(.headline)
                            .padding(.leading, 24)
                        Spacer()
                    }
                    .foregroundStyle(.green)
                )
        }
    }
}
