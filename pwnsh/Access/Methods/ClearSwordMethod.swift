import Foundation

struct ClearSwordMethod: AccessMethod {
    let id = "clearsword"
    let name = "ClearSword (recommended)"
    let credit = "TheRealClarity, opa334, rooootdev"
    let sourceURL = "https://github.com/TheRealClarity/ClearSword"

    let supportedVersions: [ClosedRange<IOSVersion>] = [
        IOSVersion(17, 0, 0)...IOSVersion(18, 7, 1)
    ]

    let requiredEntitlements: [String] = []

    let mechanism =
        "ClearSword kernel r/w exploit (CVE-2025-43520, cluster_write_contig race) " +
        "→ sandbox escape via patching sandbox extension set in kernel memory."

    let accessLevel: AccessLevel = .rootFilesystem

    let requiresManualActivation = true

    func activate() throws -> FileHandle {
        let version = IOSVersion.current()
        guard supports(version) else {
            throw AccessError.unsupportedVersion(version)
        }

        guard ds_is_ready() else {
            throw AccessError.activationFailed(
                "kernel exploit not initialized — tap Start ClearSword first")
        }

        let selfProc = ds_get_our_proc()
        guard selfProc != 0 else {
            throw AccessError.activationFailed("failed to find our process in kernel")
        }

        let result = sbx_escape(selfProc)
        guard result == 0 else {
            throw AccessError.activationFailed("sandbox escape failed (code \(result))")
        }

        return PosixFileHandle()
    }
}
