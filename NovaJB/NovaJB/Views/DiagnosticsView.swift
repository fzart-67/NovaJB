import SwiftUI

struct DiagnosticsView: View {
    @EnvironmentObject private var app: AppState
    @State private var showPassword = false

    var body: some View {
        NavigationStack {
            List {
                telemetrySection
                deviceSection
                optimizerSection
                toolsSection
            }
            .novaList()
            .navigationTitle(Text("diag.title"))
        }
        .sheet(isPresented: $showPassword) { PasswordSheet() }
    }

    // MARK: Телеметрия

    private var telemetrySection: some View {
        let t = app.telemetry
        return Section("diag.telemetry") {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("diag.ram")
                    Spacer()
                    Text("\(Format.bytes(t.ramUsed)) / \(Format.bytes(t.ramTotal))")
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: Double(t.ramUsed), total: Double(max(t.ramTotal, 1)))
                    .tint(app.accent)
            }
            row("diag.uptime", Format.duration(t.uptime))
            row("diag.battery", batteryText(t))
            row("diag.thermal", thermalText(t.thermal))
        }
    }

    private func batteryText(_ t: TelemetrySnapshot) -> String {
        guard t.batteryLevel >= 0 else { return "—" }
        let percent = Int((t.batteryLevel * 100).rounded())
        let charging = (t.batteryState == .charging || t.batteryState == .full) ? " ⚡︎" : ""
        return "\(percent)%\(charging)"
    }

    private func thermalText(_ s: ProcessInfo.ThermalState) -> String {
        switch s {
        case .nominal:  return String(localized: "thermal.nominal")
        case .fair:     return String(localized: "thermal.fair")
        case .serious:  return String(localized: "thermal.serious")
        case .critical: return String(localized: "thermal.critical")
        @unknown default: return "—"
        }
    }

    // MARK: Устройство

    private var deviceSection: some View {
        Section("diag.device") {
            row("diag.model", "\(DeviceInfo.marketingName) · \(DeviceInfo.modelIdentifier)")
            row("diag.ios", DeviceInfo.systemVersion)
            row("diag.arch", DeviceInfo.architecture)
        }
    }

    // MARK: Оптимизатор

    private var optimizerSection: some View {
        Section("diag.optimizer") {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("diag.animSpeed")
                    Spacer()
                    Text(String(format: "%.1f×", app.animationSpeed)).foregroundStyle(.secondary)
                }
                Slider(value: $app.animationSpeed, in: 0.3...2.0, step: 0.1) { editing in
                    if !editing { Task { await app.commitAnimationSpeed() } }
                }
                .tint(app.accent)
            }
            .disabled(!app.engineState.isActive)

            Button {
                Task { await app.clearCaches() }
            } label: { Label("diag.clearCaches", systemImage: "trash") }
            .disabled(!app.engineState.isActive || app.isBusy)
        }
    }

    // MARK: Инструменты

    private var toolsSection: some View {
        Section("diag.tools") {
            NavigationLink { LogViewerView() } label: { Label("diag.logs", systemImage: "doc.text.magnifyingglass") }
            NavigationLink { CrashListView() } label: { Label("diag.crashes", systemImage: "exclamationmark.triangle") }
            Button { showPassword = true } label: { Label("diag.password", systemImage: "key") }
                .disabled(!app.engineState.isActive)

            Picker(selection: $app.sshAutoOffMinutes) {
                Text("diag.ssh.off").tag(0)
                Text("10 min").tag(10)
                Text("15 min").tag(15)
                Text("30 min").tag(30)
            } label: { Label("diag.ssh.timer", systemImage: "timer") }
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Просмотр лога

struct LogViewerView: View {
    @EnvironmentObject private var app: AppState
    @State private var lines: [String] = []
    @State private var filter = ""
    @State private var loading = true

    private var shown: [String] {
        filter.isEmpty ? lines : lines.filter { $0.localizedCaseInsensitiveContains(filter) }
    }

    var body: some View {
        List {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(line.contains("Error") ? Color.red : line.contains("Warning") ? Color.orange : Color.primary)
            }
        }
        .novaList()
        .overlay { if loading { ProgressView() } }
        .searchable(text: $filter, prompt: Text("tweaks.search"))
        .navigationTitle(Text("diag.logs"))
        .task { await reload() }
        .refreshable { await reload() }
    }

    private func reload() async {
        loading = true
        lines = await app.fetchSystemLog()
        loading = false
    }
}

// MARK: - Краш-логи

struct CrashListView: View {
    @EnvironmentObject private var app: AppState
    @State private var reports: [CrashReport] = []
    @State private var loaded = false

    var body: some View {
        List {
            if loaded && reports.isEmpty {
                Text("diag.crashes.none").foregroundStyle(.secondary)
            }
            ForEach(reports) { report in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(report.process).font(.headline)
                        Spacer()
                        Text(report.date, style: .date).font(.caption).foregroundStyle(.secondary)
                    }
                    if report.culprits.isEmpty {
                        Text("diag.crashes.noTweaks").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text(report.culprits.joined(separator: ", "))
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(app.accent)
                    }
                }
            }
        }
        .novaList()
        .navigationTitle(Text("diag.crashes"))
        .task {
            reports = await app.fetchCrashReports()
            loaded = true
        }
    }
}

// MARK: - Смена пароля

struct PasswordSheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var user = "mobile"
    @State private var password = ""
    @State private var confirm = ""

    private var valid: Bool {
        password.count >= 6 && password == confirm && password != "alpine"
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("diag.password.user", selection: $user) {
                    Text("mobile").tag("mobile")
                    Text("root").tag("root")
                }
                .pickerStyle(.segmented)
                SecureField("diag.password.new", text: $password)
                SecureField("diag.password.confirm", text: $confirm)
                Text("diag.password.hint").font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle(Text("diag.password"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("common.cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.save") {
                        Task {
                            if await app.changePassword(user: user, newPassword: password) { dismiss() }
                        }
                    }
                    .disabled(!valid || app.isBusy)
                }
            }
        }
    }
}

#Preview {
    DiagnosticsView()
        .environmentObject(AppState(engine: MockJailbreakEngine()))
        .preferredColorScheme(.dark)
}
