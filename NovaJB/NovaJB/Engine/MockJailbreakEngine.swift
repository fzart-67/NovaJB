import Foundation

/// Имитация движка для симулятора Xcode, превью и тестов.
/// Проходит все состояния: Not Jailbroken → Running → Jailbroken / Safe Mode / Error.
actor MockJailbreakEngine: JailbreakEngineProtocol {
    nonisolated let displayName = "Mock Engine"

    private var state: EngineState = .notJailbroken
    private var failNextActivation = false
    private var hidden = false
    private var ssh = false
    private var tweaks: [Tweak] = [
        Tweak(name: "Cephei", filename: "Cephei.dylib", enabled: true, category: .utils),
        Tweak(name: "StatusPlus", filename: "StatusPlus.dylib", enabled: true, category: .ui),
        Tweak(name: "GridMaster", filename: "GridMaster.dylib", enabled: true, category: .ui, heavy: true),
        Tweak(name: "NetSpeed", filename: "NetSpeed.dylib", enabled: false, category: .network),
        Tweak(name: "CamTweaks", filename: "CamTweaks.dylib", enabled: true, category: .camera, heavy: true),
        Tweak(name: "VolumeSteps", filename: "VolumeSteps.dylib", enabled: true, category: .utils),
    ]

    // MARK: Отладка

    /// Следующая активация завершится ошибкой (проверка состояния `.error`).
    func armFailure() { failNextActivation = true }

    // MARK: Состояние

    func currentState() async -> EngineState { state }

    func activate(mode: LaunchMode, log: @escaping @Sendable (String) -> Void) async throws -> EngineState {
        state = .running
        let steps = [
            "Проверка окружения…",
            "Подготовка /var/jb (mock)…",
            "Запуск jailbreakd (mock)…",
            "Инициализация инъекции твиков (\(mode.rawValue))…",
        ]
        for step in steps {
            log(step)
            try await Task.sleep(nanoseconds: 450_000_000)
        }
        if failNextActivation {
            failNextActivation = false
            state = .error("Mock: имитация сбоя активации")
            throw EngineError.failed("Mock: имитация сбоя активации")
        }
        state = (mode == .safe) ? .safeMode : .jailbroken
        log("Готово.")
        return state
    }

    func deactivate(log: @escaping @Sendable (String) -> Void) async throws -> EngineState {
        log("Остановка служб (mock)…")
        try await Task.sleep(nanoseconds: 400_000_000)
        ssh = false
        state = .notJailbroken
        log("Среда выключена.")
        return state
    }

    // MARK: Действия

    func respring() async throws {
        try requireActive()
        try await Task.sleep(nanoseconds: 300_000_000)
    }

    func userspaceReboot() async throws {
        try requireActive()
        try await Task.sleep(nanoseconds: 600_000_000)
    }

    func setHidden(_ hidden: Bool) async throws {
        try requireActive()
        self.hidden = hidden
    }

    func setSSH(enabled: Bool) async throws {
        try requireActive()
        ssh = enabled
    }

    // MARK: Твики

    func listTweaks() async throws -> [Tweak] {
        try requireActive()
        return tweaks
    }

    func setTweak(filename: String, enabled: Bool) async throws {
        try requireActive()
        guard let i = tweaks.firstIndex(where: { $0.filename == filename }) else {
            throw EngineError.failed("Твик не найден: \(filename)")
        }
        tweaks[i].enabled = enabled
    }

    // MARK: Диагностика

    func readSystemLog(maxLines: Int) async throws -> [String] {
        try requireActive()
        let base = [
            "SpringBoard[112] <Notice>: Запуск интерфейса",
            "backboardd[64] <Notice>: Дисплей включён",
            "jailbreakd[210] <Notice>: Инъекция в SpringBoard (mock)",
            "mediaserverd[88] <Warning>: Буфер аудио пересоздан",
            "cfprefsd[71] <Notice>: Синхронизация настроек",
            "kernel[0] <Error>: Процесс GridMaster превысил лимит памяти (mock)",
        ]
        return Array(base.suffix(maxLines))
    }

    func crashReports() async throws -> [CrashReport] {
        try requireActive()
        return [
            CrashReport(fileName: "SpringBoard-2026-11-27-101500.ips",
                        date: Date().addingTimeInterval(-86_400),
                        process: "SpringBoard",
                        culprits: ["GridMaster.dylib"]),
            CrashReport(fileName: "Camera-2026-11-25-182200.ips",
                        date: Date().addingTimeInterval(-3 * 86_400),
                        process: "Camera",
                        culprits: ["CamTweaks.dylib", "Cephei.dylib"]),
        ]
    }

    func changePassword(user: String, newPassword: String) async throws {
        try requireActive()
        guard newPassword.count >= 6 else { throw EngineError.failed("Пароль слишком короткий") }
    }

    func clearCaches() async throws -> String {
        try requireActive()
        try await Task.sleep(nanoseconds: 500_000_000)
        return "Очищено 42 МБ (mock)"
    }

    func setAnimationSpeed(_ speed: Double) async throws {
        try requireActive()
    }

    // MARK: Вспомогательное

    private func requireActive() throws {
        guard state.isActive else { throw EngineError.notActive }
    }
}
