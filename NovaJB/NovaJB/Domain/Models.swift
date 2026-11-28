import SwiftUI

// MARK: - Состояние движка

/// Состояния, которые отображает Dashboard.
enum EngineState: Equatable, Sendable {
    case notJailbroken
    case running
    case jailbroken
    case safeMode
    case error(String)

    /// Среда `/var/jb` активна и ей можно управлять.
    var isActive: Bool {
        switch self {
        case .jailbroken, .safeMode: return true
        default: return false
        }
    }
}

/// Режим запуска (идея №1 из списка).
enum LaunchMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case normal, noTweaks, safe

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .normal:   return "mode.normal"
        case .noTweaks: return "mode.noTweaks"
        case .safe:     return "mode.safe"
        }
    }
}

enum PackageManager: String, CaseIterable, Identifiable, Sendable {
    case sileo, zebra, both

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .sileo: return "Sileo"
        case .zebra: return "Zebra"
        case .both:  return "pm.both"
        }
    }

    /// URL-схема приложения-менеджера (для кнопки «Открыть»).
    var urlScheme: String? {
        switch self {
        case .sileo, .both: return "sileo://"
        case .zebra:        return "zebra://"
        }
    }
}

// MARK: - Твики

enum TweakCategory: String, Codable, CaseIterable, Sendable {
    case ui, network, camera, utils

    var titleKey: LocalizedStringKey {
        switch self {
        case .ui:      return "cat.ui"
        case .network: return "cat.network"
        case .camera:  return "cat.camera"
        case .utils:   return "cat.utils"
        }
    }
}

struct Tweak: Identifiable, Codable, Hashable, Sendable {
    var name: String
    /// Имя файла без суффикса `.disabled`, например `MyTweak.dylib`.
    var filename: String
    var enabled: Bool
    var category: TweakCategory = .utils
    /// Помечает «тяжёлые» твики — их отключают профили «Батарея» и «Игровой».
    var heavy: Bool = false

    var id: String { filename }
}

/// Встроенные профили (идея №26).
enum TweakPreset: String, CaseIterable, Identifiable, Sendable {
    case full, game, battery

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .full:    return "profile.full"
        case .game:    return "profile.game"
        case .battery: return "profile.battery"
        }
    }

    func shouldEnable(_ tweak: Tweak) -> Bool {
        switch self {
        case .full:    return true
        case .game:    return tweak.category != .ui && !tweak.heavy
        case .battery: return !tweak.heavy
        }
    }
}

/// Формат экспорта/импорта конфигурации твиков в JSON.
struct TweakConfig: Codable {
    var version = 1
    var exportedAt = Date()
    var mode: LaunchMode
    /// filename -> включён ли
    var tweaks: [String: Bool]
}

// MARK: - Краш-логи

struct CrashReport: Identifiable, Hashable, Sendable {
    var id: String { fileName }
    var fileName: String
    var date: Date
    var process: String
    /// `.dylib`-твики, замеченные в отчёте.
    var culprits: [String]
}

// MARK: - Ошибки

enum EngineError: LocalizedError {
    case unsupported(String)
    case failed(String)
    case notActive

    var errorDescription: String? {
        switch self {
        case .unsupported(let s): return s
        case .failed(let s):      return s
        case .notActive:          return String(localized: "err.notActive")
        }
    }
}
