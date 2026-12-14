import SwiftUI

struct ContentView: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var state: LaunchState = AccessResolver.resolve()

    var body: some View {
        Group {
            switch state {
            case .terminal(let workspace):
                TerminalView(workspace: workspace)
            case .clearSword(let version):
                ClearSwordView(runner: ClearSwordRunner.shared, version: version) {
                    state = AccessResolver.resolveAfterExploit(version: version)
                }
            case .unsupported(let version):
                UnsupportedView(version: version)
            }
        }
        .onChange(of: settings.accessOverrideID) { _ in
            state = AccessResolver.resolve()
        }
        .onChange(of: settings.terminalMode) { _ in
            state = AccessResolver.resolve()
        }
    }
}
