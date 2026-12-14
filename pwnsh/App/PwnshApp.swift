import SwiftUI

@main
struct PwnshApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .modifier(HideOverlaysModifier())
        }
    }
}

enum LaunchState {
    case terminal(TerminalWorkspace)
    case clearSword(IOSVersion)
    case unsupported(IOSVersion)
}

enum AccessResolver {

    static func resolve() -> LaunchState {
        let version = IOSVersion.current()
        let model = deviceModel()

        let resolved: ResolvedAccess
        let home: String

        if AppSettings.shared.terminalMode == .normal {
            resolved = ResolvedAccess(primary: JailedMethod(), fallback: nil,
                                      effectiveLevel: .sandboxed, mhaActive: false)
            home = NSHomeDirectory()
        } else if let overrideID = AppSettings.shared.accessOverrideID,
           let forced = MethodRegistry.shared.method(id: overrideID) {
            if forced.requiresManualActivation {
                return .clearSword(version)
            }
            let mha = MHAMethod.isActive
            let level = mha ? max(forced.accessLevel, .allContainers) : forced.accessLevel
            resolved = ResolvedAccess(primary: forced, fallback: nil,
                                      effectiveLevel: level, mhaActive: mha)
            home = forced.id == "jailbreak" ? "/var/mobile" : NSHomeDirectory()
        } else if let auto = MethodRegistry.shared.resolve(for: version) {
            if auto.primary.requiresManualActivation {
                return .clearSword(version)
            }
            resolved = auto
            home = auto.primary.id == "jailbreak" ? "/var/mobile" : NSHomeDirectory()
        } else {
            resolved = ResolvedAccess(primary: JailedMethod(), fallback: nil,
                                      effectiveLevel: .sandboxed, mhaActive: false)
            home = NSHomeDirectory()
        }

        var handle: FileHandle = PosixFileHandle()
        var note: String? = nil
        let noExploitAvailable = MethodRegistry.shared.resolve(for: version) == nil
            && AppSettings.shared.terminalMode != .normal
            && AppSettings.shared.accessOverrideID == nil

        if noExploitAvailable {
            note = "iOS \(version) is not supported by any exploit - running sandboxed"
        } else if AppSettings.shared.terminalMode != .normal {
            let candidates = MethodRegistry.shared.allCandidates(for: version)
            var errors: [String] = []
            var activated = false
            for method in candidates {
                if method.requiresManualActivation {
                    return .clearSword(version)
                }
                do {
                    handle = try method.activate()
                    if method.id != resolved.primary.id {
                        note = "\(resolved.primary.name) failed - using \(method.name)"
                    }
                    activated = true
                    break
                } catch {
                    errors.append("\(method.name): \(error.localizedDescription)")
                }
            }
            if !activated && !errors.isEmpty {
                note = errors.joined(separator: " | ")
            }
        }

        let factory = {
            TerminalSession(title: "pwnsh", resolved: resolved, handle: handle,
                            deviceModel: model, iosVersion: version,
                            homeDirectory: home, activationNote: note)
        }
        return .terminal(TerminalWorkspace(factory: factory))
    }

    static func resolveAfterExploit(version: IOSVersion) -> LaunchState {
        let model = deviceModel()
        let method = ClearSwordMethod()
        let resolved = ResolvedAccess(primary: method, fallback: nil,
                                      effectiveLevel: .rootFilesystem, mhaActive: false)
        let factory = {
            TerminalSession(title: "pwnsh", resolved: resolved, handle: PosixFileHandle(),
                            deviceModel: model, iosVersion: version,
                            homeDirectory: "/var/mobile", activationNote: nil)
        }
        return .terminal(TerminalWorkspace(factory: factory))
    }

    static func deviceModel() -> String {
        if let product = MobileGestalt.copyAnswer("ProductType") { return product }
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        guard size > 0 else { return "iPhone" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.machine", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }
}

private struct HideOverlaysModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.persistentSystemOverlays(.hidden)
        } else {
            content
        }
    }
}
