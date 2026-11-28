import Foundation

/// Мост настроек между приложением NovaJB и SpringBoard-твиком NovaJBCompanion.
/// Пишет единый plist в `/var/jb/var/mobile/Library/Preferences/` и шлёт Darwin-уведомление,
/// чтобы твик применял изменения на лету без респринга.
enum CompanionPrefsBridge {
    private static let localDefaultsKey = "novajb.companion.prefs.local"

    static func sync(island: DynamicIslandConfig, tweaks: [BuiltInTweakItem], animationSpeed: Double) {
        var dict: [String: Any] = [
            "islandEnabled": island.enabled,
            "islandTimerSide": island.timerSide.rawValue,
            "islandWrapAroundNotch": island.wrapAroundNotch,
            "islandPreserveStatusBar": island.preserveStatusBar,
            "islandDefaultTimerSeconds": island.defaultTimerSeconds,
            "islandShowGlowBorder": island.showGlowBorder,
            "islandHapticFeedback": island.hapticFeedback,
            "animationSpeed": animationSpeed,
        ]
        for item in tweaks {
            dict["tweak.\(item.id)"] = item.enabled
        }
        writeDictionary(dict)
        postDarwinNotification()
    }

    static func saveSingleValue(key: String, value: Any) {
        var current = readDictionary()
        current[key] = value
        writeDictionary(current)
        postDarwinNotification()
    }

    private static func readDictionary() -> [String: Any] {
        #if targetEnvironment(simulator) || MOCK
        return (UserDefaults.standard.dictionary(forKey: localDefaultsKey)) ?? [:]
        #else
        if let dict = NSDictionary(contentsOfFile: Paths.companionPrefs) as? [String: Any] {
            return dict
        }
        return (UserDefaults.standard.dictionary(forKey: localDefaultsKey)) ?? [:]
        #endif
    }

    private static func writeDictionary(_ dict: [String: Any]) {
        UserDefaults.standard.set(dict, forKey: localDefaultsKey)
        #if !(targetEnvironment(simulator) || MOCK)
        let url = URL(fileURLWithPath: Paths.companionPrefs)
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        (dict as NSDictionary).write(to: url, atomically: true)
        #endif
    }

    private static func postDarwinNotification() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(Paths.companionNotify as CFString)
        CFNotificationCenterPostNotification(center, name, nil, nil, true)
    }
}
