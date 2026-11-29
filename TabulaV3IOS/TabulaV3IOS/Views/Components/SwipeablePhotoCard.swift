import SwiftUI

/// 滑动卡片：一张照片 + 四方向手势
/// - 上滑 / 下滑：动作由设置里的「手势设置」决定（默认上滑删除、下滑收藏）
/// - 左滑：跳过（下一张）  右滑：回看（上一张）
/// 拖动时按当前动作显示方向提示与背景色，松手超过阈值才触发。
struct SwipeablePhotoCard: View {
    let image: ImageFile
    let isFavorite: Bool
    let upConfig: SwipeActionConfig
    let downConfig: SwipeActionConfig
    /// 手势回调；动作映射到具体配置由上层处理
    let onAction: (SwipeAction) -> Void

    @State private var drag: CGSize = .zero
    private let threshold: CGFloat = 90

    enum SwipeAction {
        case up, down, skip, previous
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
                        if t.height < -threshold { action = .up }
                        else if t.height > threshold { action = .down }
                        else { action = nil }
                    } else {
                        if t.width < -threshold { action = .skip }
                        else if t.width > threshold { action = .previous }
                        else { action = nil }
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
            actionBackdrop(config: upConfig, isUp: true)
        } else if drag.height > 20 {
            actionBackdrop(config: downConfig, isUp: false)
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

    /// 按配置渲染上/下滑的背景色与提示（无操作则不显示）
    @ViewBuilder
    private func actionBackdrop(config: SwipeActionConfig, isUp: Bool) -> some View {
        if config.kind == .none {
            EmptyView()
        } else {
            let (tint, sf) = style(for: config)
            RoundedRectangle(cornerRadius: AppTheme.radius)
                .fill(tint.opacity(0.14 + 0.34 * progress))
                .overlay(
                    VStack(spacing: 4) {
                        if !isUp { Spacer() }
                        Label(label(for: config), systemImage: symbol(for: config))
                            .font(.headline)
                        Text(subtitle(for: config))
                            .font(.caption)
                        if isUp { Spacer() }
                    }
                    .padding(.vertical, 44)
                    .foregroundStyle(sf)
                )
        }
    }

    private func label(for config: SwipeActionConfig) -> String {
        switch config.kind {
        case .delete: return "删除"
        case .favorite: return isFavorite ? "取消收藏" : "收藏"
        case .classify: return "归入"
        case .skip: return "跳过"
        case .none: return ""
        }
    }

    private func subtitle(for config: SwipeActionConfig) -> String {
        switch config.kind {
        case .delete: return "移入「最近删除」"
        case .favorite: return isFavorite ? "取消星标" : "加入收藏"
        case .classify: return viewModelSafeName(config)
        case .skip: return "下一张"
        case .none: return ""
        }
    }

    private func symbol(for config: SwipeActionConfig) -> String {
        switch config.kind {
        case .favorite: return isFavorite ? "star.slash.fill" : "star.fill"
        default: return config.kind.symbol
        }
    }

    private func style(for config: SwipeActionConfig) -> (Color, Color) {
        switch config.kind {
        case .delete: return (.red, .red)
        case .favorite: return (.orange, .orange)
        case .classify: return (AppTheme.clover, AppTheme.clover)
        case .skip: return (AppTheme.clover, AppTheme.clover)
        case .none: return (.clear, .clear)
        }
    }

    /// 相册名在卡片里无法直接拿 ViewModel，用配置里带的缓存名；没有则显示通用文案
    private func viewModelSafeName(_ config: SwipeActionConfig) -> String {
        config.albumName ?? "相册"
    }
}
