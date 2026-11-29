import SwiftUI

// MARK: - 统一设计系统（减法风格 + 四叶草品牌）
/// 全局唯一的配色 / 圆角 / 间距定义，所有页面复用，保证一致性
enum AppTheme {
    /// 米白画布
    static let canvas = Color(uiColor: UIColor(red: 0.976, green: 0.973, blue: 0.960, alpha: 1))
    /// 卡片表面（比画布略亮）
    static let surface = Color(uiColor: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1))
    /// 四叶草主色
    static let clover = Color(uiColor: UIColor(red: 0.290, green: 0.545, blue: 0.427, alpha: 1))
    /// 加深的四叶草色：用作按钮底色，确保白字有足够对比度（浅色背景不再出现白字看不清）
    static let cloverDeep = Color(uiColor: UIColor(red: 0.16, green: 0.40, blue: 0.29, alpha: 1))
    /// 主文字
    static let ink = Color(uiColor: UIColor(red: 0.145, green: 0.153, blue: 0.145, alpha: 1))
    /// 次文字
    static let muted = Color(uiColor: UIColor(red: 0.545, green: 0.557, blue: 0.545, alpha: 1))
    /// 分隔线
    static let line = Color(uiColor: UIColor(red: 0.898, green: 0.898, blue: 0.886, alpha: 1))

    static let radius: CGFloat = 22
    static let radiusSmall: CGFloat = 14
    static let pad: CGFloat = 20
}

extension View {
    func appCanvas() -> some View {
        background(AppTheme.canvas.ignoresSafeArea())
    }

    /// 统一分组卡片外观
    func surfaceCard(corner: CGFloat = AppTheme.radius) -> some View {
        background(AppTheme.surface, in: RoundedRectangle(cornerRadius: corner))
            .shadow(color: AppTheme.ink.opacity(0.05), radius: 10, x: 0, y: 3)
    }
}

/// 四叶草品牌标记（与 App 图标一致：红黄绿蓝四片心形叶）
struct CloverMark: View {
    let size: CGFloat

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let leaf = s * 0.46
            let off = s * 0.25
            ZStack {
                heart(.red, .degrees(-45), CGSize(width: -off, height: -off), leaf)
                heart(Color(uiColor: UIColor(red: 1.0, green: 0.80, blue: 0.0, alpha: 1)), .degrees(45), CGSize(width: off, height: -off), leaf)
                heart(AppTheme.clover, .degrees(135), CGSize(width: -off, height: off), leaf)
                heart(Color.blue, .degrees(-135), CGSize(width: off, height: off), leaf)
            }
            .frame(width: s, height: s)
        }
        .frame(width: size, height: size)
    }

    private func heart(_ color: Color, _ rotation: Angle, _ offset: CGSize, _ leaf: CGFloat) -> some View {
        Image(systemName: "heart.fill")
            .resizable()
            .scaledToFit()
            .frame(width: leaf, height: leaf)
            .foregroundStyle(color)
            .rotationEffect(rotation)
            .offset(offset)
    }
}

/// 主 Tab 结构
struct MainTabView: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @EnvironmentObject private var permission: PhotoPermissionManager

    var body: some View {
        TabView {
            NavigationStack { DeckScreen() }
                .tabItem { Label("整理", systemImage: "rectangle.stack") }
            NavigationStack { AlbumsScreen() }
                .tabItem { Label("图集", systemImage: "square.grid.2x2") }
            NavigationStack { SettingsScreen() }
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(AppTheme.clover)
        .task { await viewModel.load() }
        .safeAreaInset(edge: .bottom) {
            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 4)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        Task {
                            try? await Task.sleep(nanoseconds: 1_800_000_000)
                            viewModel.toastMessage = nil
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.toastMessage)
        .alert("提示", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .sheet(isPresented: Binding(
            get: { permission.state == .limited },
            set: { _ in }
        )) {
            VStack(spacing: 16) {
                Image(systemName: "photo.badge.plus").font(.largeTitle)
                Text("当前仅授权了部分照片").font(.headline)
                Text("可在系统设置中允许 Tabula 访问全部照片，或选择更多照片。")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("选择更多照片") { permission.presentLimitedLibraryPicker() }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.cloverDeep)
            }
            .padding()
            .presentationDetents([.medium])
        }
    }
}

/// 统一区块标题
struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.muted)
            .textCase(.uppercase)
            .tracking(0.6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
