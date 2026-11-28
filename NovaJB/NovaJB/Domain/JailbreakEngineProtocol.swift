import Foundation

/// Граница между UI и системным слоем.
///
/// Всё, что требует привилегий, находится ЗА этим протоколом.
/// Приложение не содержит эксплойтов: активацию джейлбрейка выполняет внешний
/// движок (например, открытый Dopamine), а `RootlessEngine` лишь управляет
/// уже работающей rootless-средой `/var/jb`.
protocol JailbreakEngineProtocol: Sendable {
    var displayName: String { get }

    func currentState() async -> EngineState

    /// Запускает активацию. `log` вызывается для каждой строки журнала.
    func activate(mode: LaunchMode, log: @escaping @Sendable (String) -> Void) async throws -> EngineState
    func deactivate(log: @escaping @Sendable (String) -> Void) async throws -> EngineState

    func respring() async throws
    func userspaceReboot() async throws
    func setHidden(_ hidden: Bool) async throws
    func setSSH(enabled: Bool) async throws

    func listTweaks() async throws -> [Tweak]
    func setTweak(filename: String, enabled: Bool) async throws

    func readSystemLog(maxLines: Int) async throws -> [String]
    func crashReports() async throws -> [CrashReport]

    func changePassword(user: String, newPassword: String) async throws
    /// Возвращает короткое описание результата.
    func clearCaches() async throws -> String
    func setAnimationSpeed(_ speed: Double) async throws
}
