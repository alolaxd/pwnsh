import Foundation
#if canImport(UIKit)
import UIKit
#endif
import Darwin

enum FastFetchCommands {

    static let all: [Command] = [
        ShellCommand(name: "fastfetch", summary: "Apple-style system info", handler: fastfetch),
        ShellCommand(name: "neofetch", summary: "alias for fastfetch", handler: fastfetch)
    ]

    private static func coloredLogo(_ ctx: CommandContext) -> [String] {
        let g = ctx.colorize ? ANSI.green : ""
        let y = ctx.colorize ? ANSI.yellow : ""
        let o = ctx.colorize ? "\u{001B}[38;5;208m" : ""
        let r = ctx.colorize ? ANSI.red : ""
        let m = ctx.colorize ? ANSI.magenta : ""
        let p = ctx.colorize ? "\u{001B}[38;5;219m" : ""
        let e = ctx.colorize ? ANSI.reset : ""
        return [
            "\(g)                     ..'\(e)",
            "\(g)                 ,xNMM.\(e)",
            "\(g)               .OMMMMo\(e)",
            "\(g)               lMM\"\(e)",
            "\(g)     .;loddo:.  .olloddol;.\(e)",
            "\(g)   cKMMMMMMMMMMNWMMMMMMMMMM0:\(e)",
            "\(y) .KMMMMMMMMMMMMMMMMMMMMMMMWd.\(e)",
            "\(y) XMMMMMMMMMMMMMMMMMMMMMMMX.\(e)",
            "\(o);MMMMMMMMMMMMMMMMMMMMMMMM:\(e)",
            "\(o):MMMMMMMMMMMMMMMMMMMMMMMM:\(e)",
            "\(r).MMMMMMMMMMMMMMMMMMMMMMMMX.\(e)",
            "\(r) kMMMMMMMMMMMMMMMMMMMMMMMMWd.\(e)",
            "\(m) 'XMMMMMMMMMMMMMMMMMMMMMMMMMMk\(e)",
            "\(m)  'XMMMMMMMMMMMMMMMMMMMMMMMMK.\(e)",
            "\(p)    kMMMMMMMMMMMMMMMMMMMMMMd\(e)",
            "\(p)     ;KMMMMMMMWXXWMMMMMMMk.\(e)",
            "\(p)       \"cooc*\"    \"*coo'\"\(e)",
        ]
    }

    static func fastfetch(_ ctx: CommandContext) -> CommandResult {
        let user = ctx.env.get("USER").flatMap({ $0.isEmpty ? nil : $0 }) ?? "mobile"
        let hostName: String
        #if canImport(UIKit)
        hostName = UIDevice.current.name
        #else
        hostName = ctx.session.deviceModel
        #endif

        let info = [
            colored("\(user)@\(hostName)", ANSI.bold + ANSI.green, ctx),
            colored(String(repeating: "-", count: user.count + hostName.count + 1),
                    ANSI.gray, ctx),
            row("OS", systemInfo(), ctx),
            row("Device", ctx.session.deviceModel, ctx),
            row("Kernel", "iOS \(ctx.session.iosVersion.description)", ctx),
            row("Uptime", uptime(), ctx),
            row("CPU", "\(ProcessInfo.processInfo.processorCount) cores · \(ctx.session.deviceModel)", ctx),
            row("Memory", Formatters.humanSize(Int64(ProcessInfo.processInfo.physicalMemory)), ctx),
            row("Battery", battery(), ctx),
            row("Disk", disk(), ctx),
            row("Locale", "\(Locale.current.identifier) · \(TimeZone.current.identifier)", ctx),
            row("Shell", "pwnsh", ctx),
            row("Access", ctx.session.accessLevel.description, ctx),
            row("Commands", "\(ctx.session.engine.ordered.count)", ctx)
        ] + networkRows(ctx)

        let logo = coloredLogo(ctx)
        let logoWidth = logo.map { ANSI.strip($0).count }.max() ?? 0
        let columnWidth = logoWidth + 3
        var out = ""
        for index in 0..<max(logo.count, info.count) {
            let left: String
            if index < logo.count {
                let plain = ANSI.strip(logo[index])
                let pad = columnWidth - plain.count
                left = logo[index] + (pad > 0 ? String(repeating: " ", count: pad) : " ")
            } else {
                left = String(repeating: " ", count: columnWidth)
            }
            let right = index < info.count ? info[index] : ""
            out += left + right + "\n"
        }
        return .ok(out)
    }

    private static func colored(_ text: String, _ code: String,
                                _ ctx: CommandContext) -> String {
        ctx.colorize ? ANSI.color(code, text) : text
    }

    private static func row(_ key: String, _ value: String,
                            _ ctx: CommandContext) -> String {
        colored(key, ANSI.bold + ANSI.cyan, ctx) + ": " + value
    }

    private static func systemInfo() -> String {
        #if canImport(UIKit)
        return "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        #else
        return "iOS"
        #endif
    }

    private static func uptime() -> String {
        let seconds = Int(ProcessInfo.processInfo.systemUptime)
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        if days > 0 { return "\(days)d \(hours)h \(minutes)m" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return "\(minutes)m"
    }

    private static func battery() -> String {
        #if canImport(UIKit)
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        let level = device.batteryLevel
        guard level >= 0 else { return "n/a" }
        let state: String
        switch device.batteryState {
        case .charging:  state = "charging"
        case .full:      state = "full"
        case .unplugged: state = "on battery"
        case .unknown:   state = "unknown"
        @unknown default: state = "unknown"
        }
        return "\(Int(level * 100))% · \(state)"
        #else
        return "n/a"
        #endif
    }

    private static func disk() -> String {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(
                forPath: NSHomeDirectory()) else { return "n/a" }
        let total = (attrs[.systemSize] as? NSNumber)?.int64Value ?? 0
        let free = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        return "\(Formatters.humanSize(free)) free / \(Formatters.humanSize(total))"
    }

    private static func networkRows(_ ctx: CommandContext) -> [String] {
        networkAddresses().map { row($0.key, $0.value, ctx) }
    }

    // grab ipv4 interfaces
    private static func networkAddresses() -> [(key: String, value: String)] {
        var result: [(key: String, value: String)] = []
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let first = interfaces else { return result }
        defer { freeifaddrs(interfaces) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            let item = current.pointee
            let name = String(cString: item.ifa_name)
            if let address = item.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) {
                var sin = sockaddr_in()
                memcpy(&sin, address, MemoryLayout<sockaddr_in>.size)
                let ip = String(cString: inet_ntoa(sin.sin_addr))
                if name == "en0" {
                    result.append(("Wi-Fi", "\(name): \(ip)"))
                }
            }
            cursor = item.ifa_next
        }
        if result.isEmpty { result.append(("Network", "no IPv4 interfaces")) }
        return result
    }
}
