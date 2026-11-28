import SwiftUI

@main
struct NovaJBApp: App {
    @StateObject private var app = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .preferredColorScheme(.dark)
                .tint(app.accent)
                .task { await app.bootstrap() }
                .onChange(of: scenePhase) { phase in
                    switch phase {
                    case .background: app.lockIfNeeded()
                    case .active:
                        app.refreshTelemetry()
                        if app.isLocked { Task { await app.unlock() } }
                    default: break
                    }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var app: AppState
    private let ticker = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            TabView {
                DashboardView()
                    .tabItem { Label("tab.dashboard", systemImage: "power.circle") }
                IslandAndHubView()
                    .tabItem { Label("tab.island", systemImage: "pill.fill") }
                TweakManagerView()
                    .tabItem { Label("tab.tweaks", systemImage: "puzzlepiece.extension") }
                DiagnosticsView()
                    .tabItem { Label("tab.diagnostics", systemImage: "waveform.path.ecg") }
                SettingsView()
                    .tabItem { Label("tab.settings", systemImage: "gearshape") }
            }
            .onReceive(ticker) { _ in app.refreshTelemetry() }
            .alert(Text("toast.error"), isPresented: Binding(
                get: { app.toast != nil },
                set: { if !$0 { app.toast = nil } })
            ) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(app.toast ?? "")
            }

            if app.isLocked { LockView() }
        }
    }
}

private struct LockView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "faceid").font(.system(size: 54)).foregroundStyle(app.accent)
                Text("lock.title").font(.headline)
                Button("lock.unlock") { Task { await app.unlock() } }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
