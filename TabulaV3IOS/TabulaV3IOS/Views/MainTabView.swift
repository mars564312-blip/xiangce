import SwiftUI

// MARK: - 减法相册风格设计系统
/// 低饱和、大留白、让照片本身成为视觉焦点
enum AppTheme {
    /// 米白画布
    static let canvas = Color(uiColor: UIColor(red: 0.969, green: 0.965, blue: 0.949, alpha: 1))
    /// 四叶草主色（低饱和墨绿）
    static let clover = Color(uiColor: UIColor(red: 0.290, green: 0.545, blue: 0.427, alpha: 1))
    /// 主要文字
    static let ink = Color(uiColor: UIColor(red: 0.157, green: 0.169, blue: 0.157, alpha: 1))
    /// 次要文字
    static let muted = Color(uiColor: UIColor(red: 0.545, green: 0.557, blue: 0.545, alpha: 1))
    /// 卡片圆角
    static let radius: CGFloat = 22
    static let radiusSmall: CGFloat = 14
}

extension View {
    func appCanvas() -> some View {
        background(AppTheme.canvas.ignoresSafeArea())
    }
}

/// 主 Tab 结构（Android 版用 Compose Navigation，iOS 用 TabView）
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
            // iOS limited 权限提示：占位说明，真机上引导用户扩充可见照片范围
            VStack(spacing: 16) {
                Image(systemName: "photo.badge.plus").font(.largeTitle)
                Text("当前仅授权了部分照片").font(.headline)
                Text("可在系统设置中允许 Tabula 访问全部照片，或选择更多照片。")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("选择更多照片") { permission.presentLimitedLibraryPicker() }
                    .buttonStyle(.borderedProminent)
            }
            .padding()
            .presentationDetents([.medium])
        }
    }
}
