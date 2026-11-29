import SwiftUI

@main
struct TabulaV3App: App {
    @StateObject private var permission = PhotoPermissionManager.shared
    @StateObject private var viewModel = PhotoLibraryViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(permission)
                .environmentObject(viewModel)
                .task {
                    if permission.state == .notDetermined {
                        await permission.request()
                    }
                }
        }
    }
}

/// 根视图：权限门控 → 主界面
struct RootView: View {
    @EnvironmentObject private var permission: PhotoPermissionManager
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    var body: some View {
        Group {
            if permission.state.canReadPhotos {
                MainTabView()
            } else {
                PermissionView()
            }
        }
        // 界面配色（画布/主色/文字）均为硬编码浅色，强制浅色模式，
        // 避免系统深色模式下「未显式设色」的标题/按钮文字变白导致看不清。
        .preferredColorScheme(.light)
        .animation(.default, value: permission.state)
    }
}
