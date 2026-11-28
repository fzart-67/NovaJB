import Foundation

/// Все rootless-пути в одном месте.
enum Paths {
    static let jbRoot = "/var/jb"
    static let tweaksDir = "/var/jb/Library/MobileSubstrate/DynamicLibraries"
    static let crashDir = "/var/mobile/Library/Logs/CrashReporter"
    static let launchctl = "/var/jb/usr/bin/launchctl"
    static let sbreload = "/var/jb/usr/bin/sbreload"
    static let aptGet = "/var/jb/usr/bin/apt-get"
    static let mv = "/var/jb/bin/mv"
    static let pw = "/var/jb/usr/sbin/pw"
    static let logTool = "/var/jb/usr/bin/log"
    static let sshdPlist = "/var/jb/Library/LaunchDaemons/com.openssh.sshd.plist"

    /// Общий файл настроек между приложением NovaJB и компаньон-твиком NovaJBCompanion.
    static let companionPrefs = "/var/jb/var/mobile/Library/Preferences/com.example.novajb.tweaks.plist"
    static let companionNotify = "com.example.novajb.prefs.changed"

    static let searchPath = "/var/jb/usr/bin:/var/jb/bin:/var/jb/usr/sbin:/var/jb/sbin:/usr/bin:/bin:/usr/sbin:/sbin"
}
