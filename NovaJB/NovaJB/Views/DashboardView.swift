import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var app: AppState
    @State private var showMenu = false

    var body: some View {
        NavigationStack {
            ZStack {
                NovaBackground()
                ScrollView {
                    VStack(spacing: 22) {
                        StatusHeader()
                        ActivationButton(showMenu: $showMenu)
                        ModePicker()
                        QuickActions()
                        LogConsole()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("NovaJB")
                        .font(.system(.headline, design: .monospaced))
                        .foregroundStyle(app.accent)
                }
            }
        }
        .confirmationDialog(Text("dash.menu.title"), isPresented: $showMenu, titleVisibility: .visible) {
            Button("quick.respring") { Task { await app.respring() } }
            Button("dash.btn.deactivate", role: .destructive) { Task { await app.deactivate() } }
            Button("common.cancel", role: .cancel) {}
        }
    }
}

// MARK: - Статус

private struct StatusHeader: View {
    @EnvironmentObject private var app: AppState

    private var title: LocalizedStringKey {
        switch app.engineState {
        case .notJailbroken: return "dash.status.notJailbroken"
        case .running:       return "dash.status.running"
        case .jailbroken:    return "dash.status.jailbroken"
        case .safeMode:      return "dash.status.safeMode"
        case .error:         return "dash.status.error"
        }
    }

    private var color: Color {
        switch app.engineState {
        case .notJailbroken: return .gray
        case .running:       return .yellow
        case .jailbroken:    return app.accent
        case .safeMode:      return .orange
        case .error:         return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 10, height: 10)
                    .shadow(color: color, radius: 6)
                Text(title).font(.headline)
                Spacer()
                Text(app.engineName)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            if case .error(let message) = app.engineState {
                Text(message).font(.footnote).foregroundStyle(.red)
            }
            HStack {
                Label(Format.duration(app.telemetry.uptime), systemImage: "clock")
                Spacer()
                Label(app.launchMode.rawValue, systemImage: "slider.horizontal.3")
            }
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .novaCard()
    }
}

// MARK: - Большая кнопка

private struct ActivationButton: View {
    @EnvironmentObject private var app: AppState
    @Binding var showMenu: Bool
    @State private var pulse = false

    private var isRunning: Bool { app.engineState == .running }

    private var label: LocalizedStringKey {
        if isRunning { return "dash.btn.activating" }
        return app.engineState.isActive ? "dash.btn.manage" : "dash.btn.activate"
    }

    var body: some View {
        Button {
            Haptics.heavy()
            if app.engineState.isActive { showMenu = true }
            else { Task { await app.activate() } }
        } label: {
            ZStack {
                Circle()
                    .stroke(app.accent.opacity(0.25), lineWidth: 2)
                    .frame(width: 190, height: 190)
                    .scaleEffect(pulse ? 1.08 : 1)
                Circle()
                    .fill(RadialGradient(colors: [app.accent.opacity(0.35), .clear],
                                         center: .center, startRadius: 5, endRadius: 95))
                    .frame(width: 170, height: 170)
                Circle()
                    .strokeBorder(app.accent, lineWidth: 3)
                    .frame(width: 150, height: 150)
                    .shadow(color: app.accent.opacity(0.8), radius: pulse ? 18 : 8)
                VStack(spacing: 6) {
                    Image(systemName: isRunning ? "gearshape.2.fill" : "power")
                        .font(.system(size: 34, weight: .semibold))
                    Text(label).font(.system(.subheadline, design: .monospaced).bold())
                }
                .foregroundStyle(app.accent)
            }
        }
        .buttonStyle(.plain)
        .disabled(app.isBusy && !isRunning)
        .onChange(of: isRunning) { running in
            if running {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
            } else {
                withAnimation(.default) { pulse = false }
            }
        }
    }
}

// MARK: - Режим запуска

private struct ModePicker: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("dash.mode.title").font(.subheadline).foregroundStyle(.secondary)
            Picker("dash.mode.title", selection: $app.launchMode) {
                ForEach(LaunchMode.allCases) { Text($0.titleKey).tag($0) }
            }
            .pickerStyle(.segmented)
            .disabled(app.engineState.isActive || app.engineState == .running)
            .onChange(of: app.launchMode) { _ in Haptics.tap() }
        }
        .novaCard()
    }
}

// MARK: - Быстрые действия

private struct QuickActions: View {
    @EnvironmentObject private var app: AppState
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("dash.quick.title").font(.subheadline).foregroundStyle(.secondary)
            LazyVGrid(columns: columns, spacing: 10) {
                QuickButton(title: "quick.respring", icon: "arrow.clockwise", isOn: nil) {
                    Task { await app.respring() }
                }
                QuickButton(title: "quick.reboot", icon: "bolt.horizontal.circle", isOn: nil) {
                    Task { await app.userspaceReboot() }
                }
                QuickButton(title: "quick.hide", icon: "eye.slash", isOn: app.isHidden) {
                    Task { await app.setHidden(!app.isHidden) }
                }
                QuickButton(title: "quick.ssh", icon: "terminal", isOn: app.isSSHOn) {
                    Task { await app.setSSH(!app.isSSHOn) }
                }
            }
        }
        .novaCard()
        .opacity(app.engineState.isActive ? 1 : 0.45)
        .disabled(!app.engineState.isActive || app.isBusy)
    }
}

private struct QuickButton: View {
    @EnvironmentObject private var app: AppState
    let title: LocalizedStringKey
    let icon: String
    let isOn: Bool?
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack {
                Image(systemName: icon)
                Text(title).font(.subheadline)
                Spacer(minLength: 0)
                if let isOn {
                    Circle().fill(isOn ? app.accent : Color.gray.opacity(0.4)).frame(width: 8, height: 8)
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .foregroundStyle(isOn == true ? app.accent : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Журнал

private struct LogConsole: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("dash.log.title").font(.subheadline).foregroundStyle(.secondary)
            if app.logLines.isEmpty {
                Text("—").font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
            } else {
                ForEach(Array(app.logLines.suffix(10).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(line.hasPrefix("✖︎") ? Color.red : app.accent.opacity(0.9))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .novaCard()
    }
}

#Preview {
    DashboardView()
        .environmentObject(AppState(engine: MockJailbreakEngine()))
        .preferredColorScheme(.dark)
}
