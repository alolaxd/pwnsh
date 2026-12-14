import Foundation
#if canImport(Glibc)
import Glibc
#else
import Darwin
#endif

enum NetworkCommands {

    static let all: [Command] = [
        ShellCommand(name: "ping", summary: "ICMP echo test (ping [-c count] [-i secs] host)",
                     handler: ping),
        ShellCommand(name: "ssh", summary: "SSH login or one-shot command (ssh [-p port] [user@]host [cmd...])",
                     handler: ssh),
        ShellCommand(name: "netmon", summary: "network monitor (netmon [-n count] [--tcp|--udp])",
                     handler: netmon)
    ]

    private struct EchoHeader {
        var type: UInt8 = 8
        var code: UInt8 = 0
        var checksum: UInt16 = 0
        var identifier: UInt16 = 0
        var sequence: UInt16 = 0
    }

    static func ping(_ ctx: CommandContext) -> CommandResult {
        let args = ctx.operands
        var count = 4
        var interval = 1.0
        var i = 0

        while i < args.count {
            if args[i] == "-c", i + 1 < args.count {
                guard let n = Int(args[i + 1]), n > 0 else {
                    return .error("ping: -c needs a positive count")
                }
                count = n; i += 2
            } else if args[i] == "-i", i + 1 < args.count {
                guard let s = Double(args[i + 1]), s > 0 else {
                    return .error("ping: -i needs a positive number of seconds")
                }
                interval = s; i += 2
            } else {
                break
            }
        }

        guard i < args.count else {
            return .error("ping: usage: ping [-c count] [-i seconds] host")
        }
        let host = args[i]
        guard var destination = ipv4Address(for: host) else {
            return .error("ping: could not resolve \(host)")
        }

        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
        guard fd >= 0 else { return .error("ping: socket failed: \(errnoText())") }
        defer { close(fd) }

        var timeout = timeval(tv_sec: 1, tv_usec: 0)
        _ = withUnsafePointer(to: &timeout) {
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, $0,
                       socklen_t(MemoryLayout<timeval>.size))
        }

        let identifier = UInt16(truncatingIfNeeded: getpid())
        var samples: [Double] = []
        var output = ""

        // send icmp echo packets
        for sequence in 1...count {
            let header = EchoHeader(identifier: identifier,
                                    sequence: UInt16(truncatingIfNeeded: sequence))
            var packet = withUnsafeBytes(of: header) { [UInt8]($0) }
            packet.append(contentsOf: [UInt8](repeating: 0x61, count: 48))

            let sum = internetChecksum(packet)
            packet[2] = UInt8(sum >> 8)
            packet[3] = UInt8(sum & 0xff)

            let sentAt = monotonicNow()
            let sent = withUnsafePointer(to: &destination) { addr -> ssize_t in
                let sockaddrPtr = UnsafeRawPointer(addr).assumingMemoryBound(to: sockaddr.self)
                return packet.withUnsafeBytes { buffer in
                    sendto(fd, buffer.baseAddress, buffer.count, 0, sockaddrPtr,
                           socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if sent < 0 {
                output += "ping: send failed: \(errnoText())\n"
                break
            }

            var replyBuffer = [UInt8](repeating: 0, count: 2048)
            var from = sockaddr_in()
            var fromLength = socklen_t(MemoryLayout<sockaddr_in>.size)
            let received = withUnsafeMutablePointer(to: &from) { addr -> ssize_t in
                let sockaddrPtr = UnsafeMutableRawPointer(addr)
                    .assumingMemoryBound(to: sockaddr.self)
                return replyBuffer.withUnsafeMutableBytes { buffer in
                    recvfrom(fd, buffer.baseAddress, buffer.count, 0,
                             sockaddrPtr, &fromLength)
                }
            }

            if received > MemoryLayout<EchoHeader>.size {
                var reply = EchoHeader()
                memcpy(&reply, replyBuffer, MemoryLayout<EchoHeader>.size)
                if reply.type == 0, reply.identifier == identifier,
                   reply.sequence == UInt16(truncatingIfNeeded: sequence) {
                    let rtt = (monotonicNow() - sentAt) * 1000
                    samples.append(rtt)
                    output += "64 bytes from \(host): icmp_seq=\(sequence) " +
                              "time=\(String(format: "%.1f", rtt)) ms\n"
                } else {
                    output += "unexpected reply for icmp_seq \(sequence)\n"
                }
            } else {
                output += "Request timeout for icmp_seq \(sequence)\n"
            }

            if sequence < count { Thread.sleep(forTimeInterval: interval) }
        }

        output += "--- \(host) ping statistics ---\n"
        output += "\(count) packets transmitted, \(samples.count) received, " +
                  "\(count - samples.count) packet loss\n"
        if let average = samples.isEmpty ? nil : samples.reduce(0, +) / Double(samples.count),
           let minimum = samples.min(), let maximum = samples.max() {
            output += String(format: "round-trip min/avg/max = %.1f/%.1f/%.1f ms\n",
                             minimum, average, maximum)
        }
        return .ok(output)
    }

    private static func internetChecksum(_ bytes: [UInt8]) -> UInt16 {
        var sum: UInt32 = 0
        var i = 0
        while i + 1 < bytes.count {
            sum += (UInt32(bytes[i]) << 8) | UInt32(bytes[i + 1])
            i += 2
        }
        if i < bytes.count { sum += UInt32(bytes[i]) << 8 }
        while (sum >> 16) != 0 { sum = (sum & 0xffff) + (sum >> 16) }
        return UInt16(truncatingIfNeeded: ~sum)
    }

    private static func ipv4Address(for host: String) -> sockaddr_in? {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_DGRAM
        var resolved: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &resolved) == 0,
              let first = resolved else { return nil }
        defer { freeaddrinfo(resolved) }

        var address = sockaddr_in()
        let size = min(Int(first.pointee.ai_addrlen), MemoryLayout<sockaddr_in>.size)
        memcpy(&address, first.pointee.ai_addr, size)
        return address
    }

    private static func monotonicNow() -> Double {
        var ts = timespec()
        clock_gettime(CLOCK_MONOTONIC, &ts)
        return Double(ts.tv_sec) + Double(ts.tv_nsec) / 1e9
    }

    // parse ssh args and hand off to the session
    static func ssh(_ ctx: CommandContext) -> CommandResult {
        let args = ctx.operands
        var port = 22
        var index = 0

        if args.first == "-p" {
            guard args.count >= 2, let parsed = Int(args[1]), (1...65535).contains(parsed) else {
                return .error("ssh: -p needs a port between 1 and 65535")
            }
            port = parsed
            index = 2
        }

        guard index < args.count else {
            return .error("ssh: usage: ssh [-p port] [user@]host [command ...]")
        }

        let target = args[index]
        let command = args.dropFirst(index + 1).joined(separator: " ")
        let pieces = target.split(separator: "@", maxSplits: 1,
                                  omittingEmptySubsequences: false)
        let username: String
        let host: String
        if pieces.count == 2 {
            username = String(pieces[0])
            host = String(pieces[1])
        } else {
            username = ctx.env.get("USER").flatMap({ $0.isEmpty ? nil : $0 }) ?? "root"
            host = target
        }
        guard !host.isEmpty else { return .error("ssh: missing host") }

        let password = ctx.env.get("SSH_PASSWORD") ?? ""
        let request = SSHRequest(host: host, port: port, username: username,
                                 password: password, command: command)
        guard ctx.session.runSSH(request) else {
            return .error("ssh: this terminal cannot open network sessions")
        }
        return .ok()
    }

    // MARK: - netmon

    static func netmon(_ ctx: CommandContext) -> CommandResult {
        let args = ctx.operands
        var i = 0

        while i < args.count {
            switch args[i] {
            case "-h", "--help":
                return .ok("usage: netmon\nshow network interfaces and traffic stats\n")
            default: i += 1
            }
        }

        var out = ""
        let interfaces = networkInterfaces()
        if interfaces.isEmpty {
            return .ok("netmon: no network interfaces found\n")
        }

        if ctx.colorize {
            out += ANSI.color(ANSI.bold + ANSI.cyan, "--- network interfaces ---") + "\n"
        } else {
            out += "--- network interfaces ---\n"
        }

        let nameWidth = interfaces.map(\.name.count).max() ?? 4
        for iface in interfaces {
            let name = ctx.colorize ? ANSI.color(ANSI.bold + ANSI.green, iface.name) : iface.name
            let pad = String(repeating: " ", count: max(1, nameWidth - iface.name.count))
            let flags = iface.isUp ? (ctx.colorize ? ANSI.color(ANSI.green, "UP") : "UP")
                                   : (ctx.colorize ? ANSI.color(ANSI.red, "DOWN") : "DOWN")
            out += "  \(name)\(pad)  \(iface.address)"
            if !iface.netmask.isEmpty { out += "  mask \(iface.netmask)" }
            out += "  [\(flags)]"
            out += "\n"
        }

        out += "\n"
        let stats = interfaceStats()
        if !stats.isEmpty {
            if ctx.colorize {
                out += ANSI.color(ANSI.bold + ANSI.cyan, "--- traffic stats ---") + "\n"
            } else {
                out += "--- traffic stats ---\n"
            }
            out += "  \(Formatters.pad("IFACE", 8)) \(Formatters.lpad("RX BYTES", 12)) \(Formatters.lpad("TX BYTES", 12)) \(Formatters.lpad("RX PKTS", 10)) \(Formatters.lpad("TX PKTS", 10))\n"
            out += "  " + String(repeating: "-", count: 56) + "\n"
            for stat in stats {
                let rxBytes = Formatters.humanSize(Int64(stat.rxBytes))
                let txBytes = Formatters.humanSize(Int64(stat.txBytes))
                out += "  \(Formatters.pad(stat.name, 8)) \(Formatters.lpad(rxBytes, 12)) \(Formatters.lpad(txBytes, 12)) \(Formatters.lpad("\(stat.rxPackets)", 10)) \(Formatters.lpad("\(stat.txPackets)", 10))\n"
            }
        }

        out += "\n"
        let dns = dnsServers()
        if !dns.isEmpty {
            if ctx.colorize {
                out += ANSI.color(ANSI.bold + ANSI.cyan, "--- dns servers ---") + "\n"
            } else {
                out += "--- dns servers ---\n"
            }
            for server in dns {
                out += "  \(server)\n"
            }
        }

        return .ok(out)
    }

    private struct NetInterface {
        let name: String
        let address: String
        let netmask: String
        let isUp: Bool
    }

    private struct InterfaceStat {
        let name: String
        let rxBytes: UInt64
        let txBytes: UInt64
        let rxPackets: UInt64
        let txPackets: UInt64
    }

    private static func networkInterfaces() -> [NetInterface] {
        var result: [NetInterface] = []
        var ifaddrsPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrsPtr) == 0, let first = ifaddrsPtr else { return result }
        defer { freeifaddrs(ifaddrsPtr) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            let item = current.pointee
            let name = String(cString: item.ifa_name)
            let isUp = (item.ifa_flags & UInt32(IFF_UP)) != 0
            if let addr = item.ifa_addr {
                let family = addr.pointee.sa_family
                if family == UInt8(AF_INET) {
                    var sin = sockaddr_in()
                    memcpy(&sin, addr, MemoryLayout<sockaddr_in>.size)
                    let ip = String(cString: inet_ntoa(sin.sin_addr))

                    var maskStr = ""
                    if let mask = item.ifa_netmask {
                        var maskSin = sockaddr_in()
                        memcpy(&maskSin, mask, MemoryLayout<sockaddr_in>.size)
                        maskStr = String(cString: inet_ntoa(maskSin.sin_addr))
                    }
                    result.append(NetInterface(name: name, address: ip,
                                              netmask: maskStr, isUp: isUp))
                } else if family == UInt8(AF_INET6) {
                    var sin6 = sockaddr_in6()
                    memcpy(&sin6, addr, MemoryLayout<sockaddr_in6>.size)
                    var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                    var mutable = sin6.sin6_addr
                    inet_ntop(AF_INET6, &mutable, &buf, socklen_t(INET6_ADDRSTRLEN))
                    let ip6 = String(cString: buf)
                    result.append(NetInterface(name: name, address: ip6,
                                              netmask: "", isUp: isUp))
                }
            }
            cursor = item.ifa_next
        }
        return result
    }

    private static func interfaceStats() -> [InterfaceStat] {
        var result: [InterfaceStat] = []
        var ifaddrsPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrsPtr) == 0, let first = ifaddrsPtr else { return result }
        defer { freeifaddrs(ifaddrsPtr) }

        var seen = Set<String>()
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            let item = current.pointee
            let name = String(cString: item.ifa_name)
            if let addr = item.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
               !seen.contains(name) {
                seen.insert(name)
                if let data = item.ifa_data {
                    let stats = data.assumingMemoryBound(to: if_data.self).pointee
                    let rx = UInt64(stats.ifi_ibytes)
                    let tx = UInt64(stats.ifi_obytes)
                    let rxp = UInt64(stats.ifi_ipackets)
                    let txp = UInt64(stats.ifi_opackets)
                    if rx > 0 || tx > 0 {
                        result.append(InterfaceStat(name: name, rxBytes: rx, txBytes: tx,
                                                    rxPackets: rxp, txPackets: txp))
                    }
                }
            }
            cursor = item.ifa_next
        }
        return result
    }

    private static func dnsServers() -> [String] {
        guard let resolv = fopen("/etc/resolv.conf", "r") else { return [] }
        defer { fclose(resolv) }
        var servers: [String] = []
        var buf = [CChar](repeating: 0, count: 256)
        while fgets(&buf, Int32(buf.count), resolv) != nil {
            let line = String(cString: buf).trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("nameserver ") {
                let server = String(line.dropFirst("nameserver ".count))
                    .trimmingCharacters(in: .whitespaces)
                if !server.isEmpty { servers.append(server) }
            }
        }
        return servers
    }

    private static func errnoText() -> String { String(cString: strerror(errno)) }
}
