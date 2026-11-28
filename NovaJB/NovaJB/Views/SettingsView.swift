import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.openURL) private var openURL
    @State private var share: ShareItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("settings.appearance") {
                    HStack(spacing: 14) {
                        Text("settings.accent")
                        Spacer()
                        ForEach(AccentChoice.allCases) { choice in
                            Circle()
                                .fill(choice.color)
                                .frame(width: 26, height: 26)
                                .overlay(Circle().stroke(Color.white, lineWidth: app.accentHex == choice.rawValue ? 2 : 0))
                                .onTapGesture {
                                    Haptics.tap()
                                    app.accentHex = choice.rawValue
                                }
                        }
                    }
                    Toggle("settings.oled", isOn: $app.oledBlack).tint(app.accent)
                }

                Section("settings.security") {
                    Toggle("settings.faceid", isOn: Binding(
                        get: { app.faceIDEnabled },
                        set: { on in Task { await app.setFaceID(on) } }
                    ))
                    .tint(app.accent)
                }

                Section("settings.pm") {
                    Picker("settings.pm", selection: $app.packageManager) {
                        ForEach(PackageManager.allCases) { Text($0.titleKey).tag($0) }
                    }
                    Button("settings.pm.open") {
                        if let s = app.packageManager.urlScheme, let url = URL(string: s) { openURL(url) }
                    }
                }

                Section("settings.report") {
                    Button {
                        Task {
                            do { share = ShareItem(url: try await app.diagnosticReportURL()) }
                            catch { app.toast = error.localizedDescription }
                        }
                    } label: { Label("settings.report.export", systemImage: "doc.zipper") }
                }

                Section("settings.about") {
                    HStack {
                        Text("settings.engine")
                        Spacer()
                        Text(app.engineName).foregroundStyle(.secondary)
                    }
                }

                #if targetEnvironment(simulator) || MOCK
                Section("Debug (Mock)") {
                    Button("Simulate activation error") { Task { await app.debugArmFailure() } }
                }
                #endif
            }
            .novaList()
            .navigationTitle(Text("settings.title"))
        }
        .sheet(item: $share) { ActivityView(items: [$0.url]) }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState(engine: MockJailbreakEngine()))
        .preferredColorScheme(.dark)
}
