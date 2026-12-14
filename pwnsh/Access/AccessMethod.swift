import Foundation

enum AccessLevel: Int, Comparable, CustomStringConvertible {
    case unsupported = 0
    case sandboxed = 1
    case appContainers
    case varMobile
    case systemDirs
    case allContainers
    case rootFilesystem

    static func < (lhs: AccessLevel, rhs: AccessLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var description: String {
        switch self {
        case .unsupported:   return "unsupported"
        case .sandboxed:     return "sandbox (normal mode)"
        case .appContainers: return "app containers"
        case .varMobile:     return "/var/mobile"
        case .systemDirs:    return "system dirs"
        case .allContainers: return "all containers"
        case .rootFilesystem: return "root (jailbroken)"
        }
    }

    var badge: String {
        switch self {
        case .unsupported:   return "none"
        case .sandboxed:     return "normal"
        case .appContainers: return "containers"
        case .varMobile:     return "var/mobile"
        case .systemDirs:    return "system"
        case .allContainers: return "all"
        case .rootFilesystem: return "root"
        }
    }
}

protocol AccessMethod {
    var id: String { get }
    var name: String { get }
    var credit: String { get }
    var sourceURL: String { get }
    var supportedVersions: [ClosedRange<IOSVersion>] { get }
    var requiredEntitlements: [String] { get }
    var accessLevel: AccessLevel { get }
    var mechanism: String { get }
    var requiresManualActivation: Bool { get }
    func supports(_ version: IOSVersion) -> Bool
    func activate() throws -> FileHandle
    func canRead(path: String) -> Bool
    func canWrite(path: String) -> Bool
}

extension AccessMethod {
    func supports(_ version: IOSVersion) -> Bool {
        supportedVersions.contains { $0.contains(version) }
    }

    var requiredEntitlements: [String] { [] }
    var requiresManualActivation: Bool { false }

    func canRead(path: String) -> Bool { accessLevel > .unsupported }
    func canWrite(path: String) -> Bool { accessLevel > .unsupported }
}
