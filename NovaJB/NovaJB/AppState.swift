import SwiftUI
import UIKit

/// Единый источник правды для UI (MVVM). Все вызовы системного слоя идут через `engine`.
@MainActor
final class AppState: ObservableObject {

    // MARK: Движок

    private let engine: JailbreakEngineProtocol
    var engineName: String { engine.displayName }

    /// Симулятор и сборки с флагом MOCK работают на `MockJailbreakEngine`.
    static func makeDefaultEngine() -> JailbreakEngineProtocol {
        #if targetEnvironment(simulator) || MOCK
        return MockJailbreakEngine()
        #else
        return RootlessEngine()
        #endif
    }

    // MARK: Состояние

    @Published private(set) var engineState: EngineState = .notJailbroken
    @Published var launchMode: LaunchMode = .normal
    @Published private(set) var logLines: [String] = []
    @Published private(set) var isBusy = false
    @Published private(set) var tweaks: [Tweak] = []
    @Published private(set) var isHidden = false
    @Published private(set) var isSSHOn = false
    @Published private(set) var sshDeadline: Date?
    @Published private(set) var telemetry: TelemetrySnapshot
    @Published var animationSpeed: Double = 1.0
    @Published var islandConfig: DynamicIslandConfig = DynamicIslandConfig() {
        didSet { persistCompanionState() }
    }
    @Published var builtInTweaks: [BuiltInTweakItem] = BuiltInTweakItem.defaultCatalog {
        didSet { persistCompanionState() }
    }
    @Published var isLocked: Bool
    @Published var toast: String?

    // MARK: Настройки (UserDefaults)

    private let defaults = UserDefaults.standard
    private enum Key {
        static let accent = "accentHex", oled = "oled", faceID = "faceID"
        static let pm = "packageManager", sshMinutes = "sshAutoOffMinutes"
        static let islandConfig = "islandConfig", builtInTweaks = "builtInTweaks"
    }

    @Published var accentHex: String { didSet { defaults.set(accentHex, forKey: Key.accent) } }
    @Published var oledBlack: Bool { didSet { defaults.set(oledBlack, forKey: Key.oled) } }
    @Published var packageManager: PackageManager {
        didSet { defaults.set(packageManager.rawValue, forKey: Key.pm) }
    }
    /// 0 — не выключать автоматически.
    @Published var sshAutoOffMinutes: Int { didSet { defaults.set(sshAutoOffMinutes, forKey: Key.sshMinutes) } }
    @Published private(set) var faceIDEnabled: Bool

    var accent: Color { Color(hex: accentHex) }

    // MARK: Init

    init(engine: JailbreakEngineProtocol = AppState.makeDefaultEngine()) {
        self.engine = engine
        let d = UserDefaults.standard
        accentHex = d.string(forKey: Key.accent) ?? AccentChoice.cyan.rawValue
        oledBlack = d.object(forKey: Key.oled) as? Bool ?? true
        packageManager = PackageManager(rawValue: d.string(forKey: Key.pm) ?? "") ?? .sileo
        sshAutoOffMinutes = d.object(forKey: Key.sshMinutes) as? Int ?? 15
        let faceID = d.bool(forKey: Key.faceID)
        faceIDEnabled = faceID
        isLocked = faceID
        telemetry = TelemetrySnapshot.capture()
        if let data = d.data(forKey: Key.islandConfig),
           let decoded = try? JSONDecoder().decode(DynamicIslandConfig.self, from: data) {
            islandConfig = decoded
        }
        if let data = d.data(forKey: Key.builtInTweaks),
           let decoded = try? JSONDecoder().decode([BuiltInTweakItem].self, from: data) {
            builtInTweaks = decoded
        }
    }

    func setBuiltInTweak(id: String, enabled: Bool) {
        guard let i = builtInTweaks.firstIndex(where: { $0.id == id }) else { return }
        builtInTweaks[i].enabled = enabled
    }

    private func persistCompanionState() {
        if let data = try? JSONEncoder().encode(islandConfig) {
            defaults.set(data, forKey: Key.islandConfig)
        }
        if let data = try? JSONEncoder().encode(builtInTweaks) {
            defaults.set(data, forKey: Key.builtInTweaks)
        }
        CompanionPrefsBridge.sync(island: islandConfig, tweaks: builtInTweaks, animationSpeed: animationSpeed)
    }

    // MARK: Жизненный цикл

    func bootstrap() async {
        engineState = await engine.currentState()
        if engineState.isActive { await reloadTweaks() }
        if isLocked { await unlock() }
    }

    func refreshTelemetry() {
        telemetry = TelemetrySnapshot.capture()
        // Автоотключение SSH: таймер выполняется, пока приложение в памяти.
        if let deadline = sshDeadline, deadline < Date(), isSSHOn {
            Task { await setSSH(false) }
        }
    }

    func lockIfNeeded() { if faceIDEnabled { isLocked = true } }

    func unlock() async {
        let ok = await Biometrics.authenticate(reason: String(localized: "lock.reason"))
        if ok { isLocked = false }
    }

    func setFaceID(_ on: Bool) async {
        if on {
            // Включаем только после успешной проверки, чтобы не заблокировать себя.
            guard await Biometrics.authenticate(reason: String(localized: "lock.reason")) else { return }
        }
        faceIDEnabled = on
        defaults.set(on, forKey: Key.faceID)
    }

    // MARK: Активация

    func activate() async {
        await perform(String(localized: "log.activate")) {
            engineState = .running
            do {
                engineState = try await engine.activate(mode: launchMode) { [weak self] line in
                    Task { @MainActor in self?.append(line) }
                }
                await reloadTweaks()
            } catch {
                if case .unsupported = error as? EngineError {
                    engineState = await engine.currentState()
                } else {
                    engineState = .error(error.localizedDescription)
                }
                throw error
            }
        }
    }

    func deactivate() async {
        await perform(String(localized: "log.deactivate")) {
            engineState = try await engine.deactivate { [weak self] line in
                Task { @MainActor in self?.append(line) }
            }
            tweaks = []
            isSSHOn = false
            sshDeadline = nil
        }
    }

    // MARK: Быстрые действия

    func respring() async {
        await perform(String(localized: "quick.respring")) { try await engine.respring() }
    }

    func userspaceReboot() async {
        await perform(String(localized: "quick.reboot")) { try await engine.userspaceReboot() }
    }

    func setHidden(_ hidden: Bool) async {
        await perform(String(localized: "quick.hide")) {
            try await engine.setHidden(hidden)
            isHidden = hidden
        }
    }

    func setSSH(_ on: Bool) async {
        await perform(String(localized: "quick.ssh")) {
            try await engine.setSSH(enabled: on)
            isSSHOn = on
            sshDeadline = (on && sshAutoOffMinutes > 0)
                ? Date().addingTimeInterval(TimeInterval(sshAutoOffMinutes * 60)) : nil
        }
    }

    // MARK: Твики

    func reloadTweaks() async {
        do { tweaks = try await engine.listTweaks() }
        catch { append("✖︎ \(error.localizedDescription)") }
    }

    func setTweak(_ tweak: Tweak, enabled: Bool) async {
        await perform(tweak.name) {
            try await engine.setTweak(filename: tweak.filename, enabled: enabled)
            if let i = tweaks.firstIndex(where: { $0.id == tweak.id }) { tweaks[i].enabled = enabled }
        }
    }

    func apply(_ preset: TweakPreset) async {
        await perform(String(localized: "tweaks.profiles")) {
            for tweak in tweaks {
                let want = preset.shouldEnable(tweak)
                if want != tweak.enabled {
                    try await engine.setTweak(filename: tweak.filename, enabled: want)
                }
            }
            await reloadTweaks()
        }
    }

    /// Пишет конфигурацию во временный JSON и возвращает URL для Share Sheet.
    func exportConfigURL() throws -> URL {
        let config = TweakConfig(mode: launchMode,
                                 tweaks: Dictionary(uniqueKeysWithValues: tweaks.map { ($0.filename, $0.enabled) }))
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("novajb-config.json")
        try enc.encode(config).write(to: url, options: .atomic)
        return url
    }

    func importConfig(from url: URL) async {
        await perform(String(localized: "tweaks.import")) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let dec = JSONDecoder()
            dec.dateDecodingStrategy = .iso8601
            let config = try dec.decode(TweakConfig.self, from: Data(contentsOf: url))
            guard config.version == 1 else { throw EngineError.failed("Неподдерживаемая версия конфигурации") }
            launchMode = config.mode
            for tweak in tweaks {
                if let want = config.tweaks[tweak.filename], want != tweak.enabled {
                    try await engine.setTweak(filename: tweak.filename, enabled: want)
                }
            }
            await reloadTweaks()
        }
    }

    // MARK: Диагностика и оптимизация

    func fetchSystemLog() async -> [String] {
        do { return try await engine.readSystemLog(maxLines: 300) }
        catch { return ["✖︎ \(error.localizedDescription)"] }
    }

    func fetchCrashReports() async -> [CrashReport] {
        (try? await engine.crashReports()) ?? []
    }

    func changePassword(user: String, newPassword: String) async -> Bool {
        var ok = false
        await perform(String(localized: "diag.password")) {
            try await engine.changePassword(user: user, newPassword: newPassword)
            ok = true
        }
        return ok
    }

    func clearCaches() async {
        await perform(String(localized: "diag.clearCaches")) {
            append(try await engine.clearCaches())
        }
    }

    func commitAnimationSpeed() async {
        await perform(String(localized: "diag.animSpeed")) {
            try await engine.setAnimationSpeed(animationSpeed)
        }
    }

    /// Диагностический отчёт без персональных данных (идея №99, в виде .txt).
    func diagnosticReportURL() async throws -> URL {
        let crashes = await fetchCrashReports()
        var lines: [String] = [
            "NovaJB diagnostic report",
            "Date: \(ISO8601DateFormatter().string(from: Date()))",
            "Device: \(DeviceInfo.marketingName) (\(DeviceInfo.modelIdentifier))",
            "iOS: \(DeviceInfo.systemVersion), arch: \(DeviceInfo.architecture)",
            "Engine: \(engineName), state: \(String(describing: engineState))",
            "Mode: \(launchMode.rawValue)",
            "", "Tweaks:",
        ]
        lines += tweaks.map { "  [\($0.enabled ? "on " : "off")] \($0.filename)" }
        lines += ["", "Crashes:"]
        lines += crashes.map { "  \($0.process) — \($0.culprits.joined(separator: ", "))" }
        lines += ["", "App log:"] + logLines.suffix(30)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("novajb-report.txt")
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: Отладка (только Mock)

    func debugArmFailure() async {
        if let mock = engine as? MockJailbreakEngine { await mock.armFailure() }
    }

    // MARK: Внутреннее

    func append(_ line: String) {
        logLines.append(line)
        if logLines.count > 500 { logLines.removeFirst(logLines.count - 500) }
    }

    /// Единая обёртка: блокировка повторных нажатий, журнал, haptics.
    private func perform(_ title: String, _ block: () async throws -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        append("▶︎ \(title)")
        do {
            try await block()
            Haptics.success()
        } catch {
            append("✖︎ \(error.localizedDescription)")
            toast = error.localizedDescription
            Haptics.error()
        }
    }
}
