import SwiftUI
import UniformTypeIdentifiers

struct TweakManagerView: View {
    @EnvironmentObject private var app: AppState
    @State private var query = ""
    @State private var share: ShareItem?
    @State private var importing = false

    private var filtered: [Tweak] {
        query.isEmpty ? app.tweaks : app.tweaks.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !app.engineState.isActive {
                    ContentUnavailable(title: "tweaks.empty", icon: "puzzlepiece.extension")
                } else {
                    List {
                        Section("tweaks.profiles") {
                            HStack(spacing: 8) {
                                ForEach(TweakPreset.allCases) { preset in
                                    Button {
                                        Haptics.tap()
                                        Task { await app.apply(preset) }
                                    } label: {
                                        Text(preset.titleKey)
                                            .font(.footnote.bold())
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(app.accent.opacity(0.18), in: Capsule())
                                            .foregroundStyle(app.accent)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .listRowBackground(Color.clear)
                        }

                        Section {
                            ForEach(filtered) { tweak in
                                TweakRow(tweak: tweak)
                            }
                        } footer: {
                            Text("tweaks.restartNote")
                        }
                    }
                    .searchable(text: $query, prompt: Text("tweaks.search"))
                    .refreshable { await app.reloadTweaks() }
                }
            }
            .novaList()
            .navigationTitle(Text("tweaks.title"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            do { share = ShareItem(url: try app.exportConfigURL()) }
                            catch { app.toast = error.localizedDescription }
                        } label: { Label("tweaks.export", systemImage: "square.and.arrow.up") }
                        Button { importing = true } label: {
                            Label("tweaks.import", systemImage: "square.and.arrow.down")
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                    .disabled(!app.engineState.isActive)
                }
            }
        }
        .sheet(item: $share) { ActivityView(items: [$0.url]) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { Task { await app.importConfig(from: url) } }
        }
    }
}

private struct TweakRow: View {
    @EnvironmentObject private var app: AppState
    let tweak: Tweak

    var body: some View {
        Toggle(isOn: Binding(
            get: { tweak.enabled },
            set: { newValue in
                Haptics.tap()
                Task { await app.setTweak(tweak, enabled: newValue) }
            })
        ) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tweak.name)
                HStack(spacing: 6) {
                    Text(tweak.category.titleKey)
                    if tweak.heavy { Image(systemName: "flame").foregroundStyle(.orange) }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .tint(app.accent)
        .disabled(app.isBusy)
    }
}

/// Заглушка пустого состояния, совместимая с iOS 16.
struct ContentUnavailable: View {
    let title: LocalizedStringKey
    let icon: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 42)).foregroundStyle(.secondary)
            Text(title).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    TweakManagerView()
        .environmentObject(AppState(engine: MockJailbreakEngine()))
        .preferredColorScheme(.dark)
}
