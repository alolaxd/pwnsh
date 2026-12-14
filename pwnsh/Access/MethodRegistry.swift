import Foundation

struct ResolvedAccess {
    let primary: AccessMethod
    let fallback: AccessMethod?
    let effectiveLevel: AccessLevel
    let mhaActive: Bool
}

final class MethodRegistry {

    static let shared = MethodRegistry()

    let methods: [AccessMethod]

    private var selectable: [AccessMethod] {
        methods.filter { !$0.supportedVersions.isEmpty }
    }

    init(methods: [AccessMethod]? = nil) {
        self.methods = methods ?? [
            JailbreakMethod(),
            ClearSwordMethod(),
            HotdogMethod(),
            BlobswapMethod(),
            WorseQueryMethod(),
            AppIntentsMethod(),
            BadQueryMethod(),
            MHAMethod(),
            CacheRedirectMethod()
        ]
    }

    func best(for version: IOSVersion) -> AccessMethod? {
        let candidates = selectable
            .filter { $0.id != MHAMethod().id && $0.supports(version) }
        guard !candidates.isEmpty else { return nil }

        return candidates.enumerated().max { a, b in
            if a.element.accessLevel != b.element.accessLevel {
                return a.element.accessLevel < b.element.accessLevel
            }
            return a.offset > b.offset
        }?.element
    }

    func fallback(for version: IOSVersion, excluding primary: AccessMethod) -> AccessMethod? {
        let candidates = selectable.filter {
            $0.id != primary.id && $0.id != MHAMethod().id && $0.supports(version)
        }
        guard !candidates.isEmpty else { return nil }
        return candidates.enumerated().max { a, b in
            if a.element.accessLevel != b.element.accessLevel {
                return a.element.accessLevel < b.element.accessLevel
            }
            return a.offset > b.offset
        }?.element
    }

    func resolve(for version: IOSVersion) -> ResolvedAccess? {
        guard let primary = best(for: version) else { return nil }
        let fb = fallback(for: version, excluding: primary)

        let mhaActive = MHAMethod.isActive
        let level = mhaActive ? max(primary.accessLevel, .allContainers)
                              : primary.accessLevel

        return ResolvedAccess(primary: primary, fallback: fb,
                              effectiveLevel: level, mhaActive: mhaActive)
    }

    func allCandidates(for version: IOSVersion) -> [AccessMethod] {
        selectable
            .filter { $0.id != MHAMethod().id && $0.supports(version) }
            .sorted { a, b in
                if a.accessLevel != b.accessLevel { return a.accessLevel > b.accessLevel }
                return false
            }
    }

    func method(id: String) -> AccessMethod? {
        methods.first { $0.id == id }
    }
}
