import Foundation

/// Управление УЖЕ активной rootless-средой `/var/jb`.
///
/// Активацию (эксплуатацию ядра) этот класс не выполняет и не должен:
/// `activate` намеренно бросает `.unsupported`. Чтобы запускать джейлбрейк из приложения,
/// реализуйте `JailbreakEngineProtocol` поверх открытого движка (например, Dopamine, MIT)
/// и подставьте его в `AppState.makeDefaultEngine()`.
struct RootlessEngine: JailbreakEngineProtocol {
    let displayName = "Rootless /var/jb"

    private static let disabledSuffix = ".disabled"

    // MARK: Состояние

    func currentState() async -> EngineState {
        let fm = FileManager.default
        let active = fm.fileExists(atPath: Paths.jbRoot) && fm.isExecutableFile(atPath: Paths.sbreload)
        return active ? .jailbroken : .notJailbroken
    }

    func activate(mode: LaunchMode, log: @escaping @Sendable (String) -> Void) async throws -> EngineState {
        throw EngineError.unsupported(String(localized: "err.noActivation"))
    }

    func deactivate(log: @escaping @Sendable (String) -> Void) async throws -> EngineState {
        throw EngineError.unsupported(String(localized: "err.noActivation"))
    }

    // MARK: Действия

    func respring() async throws {
        try requireActive()
        _ = try await ProcessRunner.runAsync(Paths.sbreload)
    }

    func userspaceReboot() async throws {
        try requireActive()
        _ = try await ProcessRunner.runAsync(Paths.launchctl, ["reboot", "userspace"])
    }

    func setHidden(_ hidden: Bool) async throws {
        throw EngineError.unsupported(String(localized: "err.needsEngine"))
    }

    func setSSH(enabled: Bool) async throws {
        try requireActive()
        let result = try await ProcessRunner.runAsync(
            Paths.launchctl, [enabled ? "load" : "unload", "-w", Paths.sshdPlist])
        guard result.ok else { throw EngineError.failed(result.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    // MARK: Твики

    func listTweaks() async throws -> [Tweak] {
        try requireActive()
        let fm = FileManager.default
        let files = try fm.contentsOfDirectory(atPath: Paths.tweaksDir)
        var result: [Tweak] = []
        for file in files {
            let enabled: Bool
            let base: String
            if file.hasSuffix(".dylib") {
                enabled = true; base = file
            } else if file.hasSuffix(".dylib" + Self.disabledSuffix) {
                enabled = false; base = String(file.dropLast(Self.disabledSuffix.count))
            } else { continue }
            let name = String(base.dropLast(".dylib".count))
            result.append(Tweak(name: name, filename: base, enabled: enabled))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Выключение = переименование `X.dylib` → `X.dylib.disabled` от имени root через `mv`.
    /// (FileManager.moveItem из процесса mobile получает Permission Denied в /var/jb.)
    func setTweak(filename: String, enabled: Bool) async throws {
        try requireActive()
        guard !filename.contains("/"), filename.hasSuffix(".dylib") else {
            throw EngineError.failed("Некорректное имя твика")
        }
        let on = Paths.tweaksDir + "/" + filename
        let off = on + Self.disabledSuffix
        let fm = FileManager.default
        let mvPath = fm.isExecutableFile(atPath: Paths.mv) ? Paths.mv : "/bin/mv"

        if enabled, fm.fileExists(atPath: off) {
            let r = try await ProcessRunner.runAsync(mvPath, [off, on])
            guard r.ok else { throw EngineError.failed(r.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
        } else if !enabled, fm.fileExists(atPath: on) {
            let r = try await ProcessRunner.runAsync(mvPath, [on, off])
            guard r.ok else { throw EngineError.failed(r.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
    }

    // MARK: Диагностика

    func readSystemLog(maxLines: Int) async throws -> [String] {
        try requireActive()
        let result = try await ProcessRunner.runAsync(
            Paths.logTool, ["show", "--last", "5m", "--style", "compact"])
        guard result.ok else { throw EngineError.unsupported(String(localized: "err.noLogTool")) }
        let lines = result.output.split(separator: "
", omittingEmptySubsequences: true).map(String.init)
        return Array(lines.suffix(maxLines))
    }

    func crashReports() async throws -> [CrashReport] {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(atPath: Paths.crashDir)) ?? []
        let pattern = try NSRegularExpression(pattern: #"/DynamicLibraries/([^"\\s/]+\.dylib)"#)

        var reports: [CrashReport] = []
        for file in files where file.hasSuffix(".ips") {
            let path = Paths.crashDir + "/" + file
            let attrs = try? fm.attributesOfItem(atPath: path)
            let date = (attrs?[.modificationDate] as? Date) ?? .distantPast
            guard let handle = FileHandle(forReadingAtPath: path) else { continue }
            let data = handle.readData(ofLength: 2_000_000)
            try? handle.close()
            let text = String(decoding: data, as: UTF8.self)

            let ns = text as NSString
            var found = Set<String>()
            for m in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                found.insert(ns.substring(with: m.range(at: 1)))
            }
            let process = file.components(separatedBy: "-20").first ?? file
            reports.append(CrashReport(fileName: file, date: date, process: process, culprits: found.sorted()))
        }
        return Array(reports.sorted { $0.date > $1.date }.prefix(30))
    }

    func changePassword(user: String, newPassword: String) async throws {
        try requireActive()
        guard ["root", "mobile"].contains(user) else { throw EngineError.failed("Неизвестный пользователь") }
        guard newPassword.count >= 6, !newPassword.contains("
") else {
            throw EngineError.failed("Недопустимый пароль")
        }
        let r = try await ProcessRunner.runAsync(Paths.pw, ["usermod", user, "-h", "0"], stdin: newPassword + "
")
        guard r.ok else { throw EngineError.failed(r.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    /// Безопасная очистка: только кэш пакетного менеджера (`apt-get clean`).
    func clearCaches() async throws -> String {
        try requireActive()
        let r = try await ProcessRunner.runAsync(Paths.aptGet, ["clean"])
        guard r.ok else { throw EngineError.failed(r.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return String(localized: "msg.aptCleaned")
    }

    /// Передаёт скорость анимаций в компаньон-твик NovaJBCompanion через общий plist.
    func setAnimationSpeed(_ speed: Double) async throws {
        try requireActive()
        CompanionPrefsBridge.saveSingleValue(key: "animationSpeed", value: speed)
    }

    // MARK: Вспомогательное

    private func requireActive() throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: Paths.jbRoot), fm.isExecutableFile(atPath: Paths.sbreload) else {
            throw EngineError.notActive
        }
    }
}
