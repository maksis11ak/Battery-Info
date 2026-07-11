// battery_info.swift
import Foundation

struct BatteryInfo {
    var percent: Double
    var status: String
    var powerPlugged: Bool
    var timeRemainingMinutes: Int?
}

func getBattery() -> BatteryInfo? {
    #if os(macOS)
    return getBatteryMac()
    #elseif os(Linux)
    return getBatteryLinux()
    #elseif os(Windows)
    return getBatteryWindows()
    #else
    return nil
    #endif
}

func getBatteryMac() -> BatteryInfo? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    task.arguments = ["-g", "batt"]
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    try? task.run()
    task.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    guard let output = String(data: data, encoding: .utf8) else { return nil }
    var info = BatteryInfo(percent: 0, status: "unknown", powerPlugged: false, timeRemainingMinutes: nil)
    let lines = output.split(separator: "\n")
    for line in lines {
        if line.contains("InternalBattery") {
            let parts = line.split(separator: " ")
            for (i, part) in parts.enumerated() {
                let str = String(part)
                if str.contains("%") {
                    let pctStr = str.replacingOccurrences(of: "%", with: "")
                    if let pct = Double(pctStr) {
                        info.percent = pct
                    }
                }
                if str == "charging" || str == "discharging" || str == "full" {
                    info.status = str
                    info.powerPlugged = (str == "charging" || str == "full")
                }
                if str == "remaining" && i > 0 {
                    let timeStr = String(parts[i-1])
                    if timeStr.contains(":") {
                        let components = timeStr.split(separator: ":")
                        if components.count == 2 {
                            if let h = Int(components[0]), let m = Int(components[1]) {
                                info.timeRemainingMinutes = h * 60 + m
                            }
                        }
                    }
                }
            }
        }
    }
    return info
}

func getBatteryLinux() -> BatteryInfo? {
    let base = "/sys/class/power_supply/BAT0"
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: base, isDirectory: &isDir) && isDir.boolValue else { return nil }
    func readFile(_ name: String) -> String? {
        let path = base + "/" + name
        return try? String(contentsOfFile: path).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let status = readFile("status")?.lowercased()
    var info = BatteryInfo(percent: 0, status: status ?? "unknown", powerPlugged: false, timeRemainingMinutes: nil)
    info.powerPlugged = (status == "charging" || status == "full")
    if let energyNow = readFile("energy_now"), let energyFull = readFile("energy_full"),
       let now = Double(energyNow), let full = Double(energyFull), full > 0 {
        info.percent = (now / full) * 100
    } else if let cap = readFile("capacity"), let pct = Double(cap) {
        info.percent = pct
    }
    return info
}

func getBatteryWindows() -> BatteryInfo? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    task.arguments = ["wmic", "path", "Win32_Battery", "get", "EstimatedChargeRemaining,Status,EstimatedRunTime"]
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    try? task.run()
    task.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    guard let output = String(data: data, encoding: .utf8) else { return nil }
    let lines = output.split(separator: "\n")
    var info = BatteryInfo(percent: 0, status: "unknown", powerPlugged: false, timeRemainingMinutes: nil)
    for line in lines {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.hasPrefix("EstimatedChargeRemaining") { continue }
        let parts = trimmed.split(separator: " ").map(String.init)
        if parts.count >= 1 { info.percent = Double(parts[0]) ?? 0 }
        if parts.count >= 2 {
            let code = Int(parts[1]) ?? 0
            switch code {
            case 1: info.status = "discharging"
            case 2: info.status = "charging"
            case 3: info.status = "full"
            default: info.status = "unknown"
            }
            info.powerPlugged = (info.status == "charging" || info.status == "full")
        }
        if parts.count >= 3 {
            info.timeRemainingMinutes = Int(parts[2])
        }
    }
    return info
}

func formatTime(minutes: Int?) -> String {
    guard let mins = minutes, mins > 0 else { return "N/A" }
    let h = mins / 60
    let m = mins % 60
    if h > 0 { return "\(h)h \(m)m" }
    return "\(m)m"
}

func display(info: BatteryInfo?) {
    guard let info = info else {
        print("No battery found.")
        return
    }
    let icon: String
    if info.status == "charging" { icon = "⚡" }
    else if info.status == "discharging" { icon = "🔋" }
    else { icon = "✅" }
    print("🔋 Battery Status")
    print("  Charge: \(String(format: "%.1f", info.percent))%")
    print("  Status: \(icon) \(info.status)")
    if let time = info.timeRemainingMinutes {
        print("  Time remaining: \(formatTime(minutes: time))")
    }
}

func main() {
    let args = CommandLine.arguments
    var monitor = false
    var interval = 2
    var i = 1
    while i < args.count {
        let arg = args[i]
        if arg == "--monitor" || arg == "-m" {
            monitor = true
        } else if (arg == "--interval" || arg == "-i") && i+1 < args.count {
            if let val = Int(args[i+1]) {
                interval = val
                i += 1
            }
        }
        i += 1
    }

    if monitor {
        while true {
            let info = getBattery()
            display(info: info)
            Thread.sleep(forTimeInterval: TimeInterval(interval))
            print("\u{001B}[F\u{001B}[F\u{001B}[F\u{001B}[F\u{001B}[F", terminator: "")
        }
    } else {
        let info = getBattery()
        display(info: info)
    }
}

main()
