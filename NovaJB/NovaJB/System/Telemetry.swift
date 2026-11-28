import UIKit
import Darwin

/// Снимок метрик устройства. Всё доступно без привилегий.
/// Реальная ёмкость в мА·ч и число циклов требуют IOKit (`AppleSmartBattery`) — в Roadmap.
struct TelemetrySnapshot {
    var ramUsed: UInt64
    var ramTotal: UInt64
    var uptime: TimeInterval
    var batteryLevel: Float          // 0…1, либо -1 если неизвестно
    var batteryState: UIDevice.BatteryState
    var thermal: ProcessInfo.ThermalState

    @MainActor
    static func capture() -> TelemetrySnapshot {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let mem = memory()
        return TelemetrySnapshot(
            ramUsed: mem.used,
            ramTotal: ProcessInfo.processInfo.physicalMemory,
            uptime: ProcessInfo.processInfo.systemUptime,
            batteryLevel: UIDevice.current.batteryLevel,
            batteryState: UIDevice.current.batteryState,
            thermal: ProcessInfo.processInfo.thermalState
        )
    }

    private static func memory() -> (used: UInt64, total: UInt64) {
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        var stats = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let total = ProcessInfo.processInfo.physicalMemory
        guard result == KERN_SUCCESS else { return (0, total) }
        let page = UInt64(vm_kernel_page_size)
        let used = (UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page
        return (used, total)
    }
}

/// Информация об устройстве (идея №88, без ECID и прочих идентификаторов).
enum DeviceInfo {
    static var modelIdentifier: String {
        var u = utsname()
        uname(&u)
        return withUnsafePointer(to: &u.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }

    static var marketingName: String {
        switch modelIdentifier {
        case "iPhone10,3", "iPhone10,6": return "iPhone X"
        default: return modelIdentifier
        }
    }

    static var systemVersion: String { UIDevice.current.systemVersion }

    static var architecture: String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #else
        return "unknown"
        #endif
    }
}

enum Format {
    static func bytes(_ v: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(v), countStyle: .memory)
    }

    static func duration(_ t: TimeInterval) -> String {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.day, .hour, .minute]
        f.unitsStyle = .abbreviated
        f.maximumUnitCount = 2
        return f.string(from: t) ?? "—"
    }
}
