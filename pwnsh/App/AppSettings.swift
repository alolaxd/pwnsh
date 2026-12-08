import SwiftUI

struct AppIconOption: Identifiable, Equatable {
    let id: String
    let displayName: String
    let alternateName: String?
    let accent: Color

    static let options: [AppIconOption] = [
        .init(id: "default", displayName: "Green",   alternateName: nil,            accent: ANSIPalette.classic.green),
        .init(id: "amber",   displayName: "Amber",   alternateName: "AppIcon-Amber",   accent: ANSIPalette.amber.foreground),
        .init(id: "magenta", displayName: "Magenta", alternateName: "AppIcon-Magenta", accent: ANSIPalette.classic.magenta),
        .init(id: "mono",    displayName: "Mono",    alternateName: "AppIcon-Mono",    accent: Color.white)
    ]
}

enum TerminalMode: String, CaseIterable {
    case normal
    case elevated
}

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let theme = "pwnsh.themeID"
        static let accessOverride = "pwnsh.accessOverrideID"
        static let terminalMode = "pwnsh.terminalMode"
        static let terminalTextSize = "pwnsh.terminalTextSize"
    }

    @Published var themeID: String {
        didSet { defaults.set(themeID, forKey: Keys.theme) }
    }

    @Published var accessOverrideID: String? {
        didSet { defaults.set(accessOverrideID, forKey: Keys.accessOverride) }
    }

    @Published var terminalMode: TerminalMode {
        didSet { defaults.set(terminalMode.rawValue, forKey: Keys.terminalMode) }
    }

    @Published var currentIconName: String?
    
    @Published var terminalTextSize: Int {
        didSet { defaults.set(terminalTextSize, forKey: Keys.terminalTextSize) }
    }

    private init() {
        self.themeID = defaults.string(forKey: Keys.theme) ?? ANSIPalette.classic.id
        self.accessOverrideID = defaults.string(forKey: Keys.accessOverride)
        self.terminalMode = TerminalMode(rawValue: defaults.string(forKey: Keys.terminalMode) ?? "")
                            ?? .normal
        #if canImport(UIKit)
        self.currentIconName = UIApplication.shared.alternateIconName
        #endif
        let storedSize = defaults.object(forKey: Keys.terminalTextSize) as? Int
        self.terminalTextSize = storedSize ?? 14
    }

    var palette: ANSIPalette { ANSIPalette.preset(id: themeID) }

    func selectTheme(_ id: String) { themeID = id }

    var currentIcon: AppIconOption {
        AppIconOption.options.first { $0.alternateName == currentIconName } ?? AppIconOption.options[0]
    }

    func selectIcon(_ option: AppIconOption, completion: ((Error?) -> Void)? = nil) {
        #if canImport(UIKit)
        guard UIApplication.shared.supportsAlternateIcons else {
            completion?(nil); return
        }
        UIApplication.shared.setAlternateIconName(option.alternateName) { [weak self] error in
            if error == nil { self?.currentIconName = option.alternateName }
            completion?(error)
        }
        #else
        currentIconName = option.alternateName
        completion?(nil)
        #endif
    }
}
