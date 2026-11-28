import Foundation
import Darwin

struct ProcessResult: Sendable {
    let status: Int32
    let output: String
    var ok: Bool { status == 0 }
}

// Приватные функции libSystem для запуска процесса от имени root.
// Работают только у приложения, подписанного с entitlement
// `com.apple.private.persona-mgmt` (см. Resources/entitlements.plist).
@_silgen_name("posix_spawnattr_set_persona_np")
private func posix_spawnattr_set_persona_np(_ attr: UnsafeMutablePointer<posix_spawnattr_t?>, _ personaID: uid_t, _ flags: UInt32) -> Int32
@_silgen_name("posix_spawnattr_set_persona_uid_np")
private func posix_spawnattr_set_persona_uid_np(_ attr: UnsafeMutablePointer<posix_spawnattr_t?>, _ uid: uid_t) -> Int32
@_silgen_name("posix_spawnattr_set_persona_gid_np")
private func posix_spawnattr_set_persona_gid_np(_ attr: UnsafeMutablePointer<posix_spawnattr_t?>, _ gid: gid_t) -> Int32

/// Запуск внешних утилит через `posix_spawn` без shell.
enum ProcessRunner {
    private static let personaOverride: UInt32 = 1   // POSIX_SPAWN_PERSONA_FLAGS_OVERRIDE

    /// Синхронный запуск. Аргументы передаются массивом, поэтому инъекция через shell невозможна.
    static func run(_ path: String,
                    _ args: [String] = [],
                    stdin input: String? = nil,
                    asRoot: Bool = true) throws -> ProcessResult {
        var inPipe: [Int32] = [0, 0]
        var outPipe: [Int32] = [0, 0]
        guard pipe(&inPipe) == 0, pipe(&outPipe) == 0 else {
            throw EngineError.failed("pipe() завершился ошибкой")
        }

        var actions: posix_spawn_file_actions_t? = nil
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, inPipe[0], 0)
        posix_spawn_file_actions_adddup2(&actions, outPipe[1], 1)
        posix_spawn_file_actions_adddup2(&actions, outPipe[1], 2)
        for fd in inPipe + outPipe { posix_spawn_file_actions_addclose(&actions, fd) }

        var attr: posix_spawnattr_t? = nil
        posix_spawnattr_init(&attr)
        defer { posix_spawnattr_destroy(&attr) }
        if asRoot {
            _ = posix_spawnattr_set_persona_np(&attr, 99, personaOverride)
            _ = posix_spawnattr_set_persona_uid_np(&attr, 0)
            _ = posix_spawnattr_set_persona_gid_np(&attr, 0)
        }

        let argv: [UnsafeMutablePointer<CChar>?] = ([path] + args).map { strdup($0) } + [nil]
        let envp: [UnsafeMutablePointer<CChar>?] = [
            strdup("PATH=" + Paths.searchPath), nil,
        ]
        defer {
            argv.forEach { free($0) }
            envp.forEach { free($0) }
        }

        var pid: pid_t = 0
        let rc = posix_spawn(&pid, path, &actions, &attr, argv, envp)

        close(inPipe[0])
        close(outPipe[1])

        guard rc == 0 else {
            close(inPipe[1]); close(outPipe[0])
            throw EngineError.failed("Не удалось запустить \(path) (код \(rc))")
        }

        if let input, let data = input.data(using: .utf8) {
            data.withUnsafeBytes { _ = write(inPipe[1], $0.baseAddress, data.count) }
        }
        close(inPipe[1])

        var collected = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(outPipe[0], &buffer, buffer.count)
            if n <= 0 { break }
            collected.append(buffer, count: n)
        }
        close(outPipe[0])

        var status: Int32 = 0
        waitpid(pid, &status, 0)
        // WEXITSTATUS: старший байт слова статуса
        let exitCode = (status >> 8) & 0xFF
        return ProcessResult(status: exitCode, output: String(decoding: collected, as: UTF8.self))
    }

    /// Асинхронная обёртка: блокирующий вызов уходит с главного потока.
    static func runAsync(_ path: String,
                         _ args: [String] = [],
                         stdin input: String? = nil) async throws -> ProcessResult {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                do { cont.resume(returning: try run(path, args, stdin: input)) }
                catch { cont.resume(throwing: error) }
            }
        }
    }
}
