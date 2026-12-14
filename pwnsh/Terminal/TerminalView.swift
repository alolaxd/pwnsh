import SwiftUI

final class TerminalWorkspace: ObservableObject {
    @Published var sessions: [TerminalSession]
    @Published var selected: Int = 0

    private let factory: () -> TerminalSession

    init(factory: @escaping () -> TerminalSession) {
        self.factory = factory
        self.sessions = [factory()]
    }

    var current: TerminalSession { sessions[min(selected, sessions.count - 1)] }

    func newTab() {
        sessions.append(factory())
        selected = sessions.count - 1
    }

    func closeTab(_ index: Int) {
        guard sessions.count > 1, sessions.indices.contains(index) else { return }
        sessions.remove(at: index)
        selected = min(selected, sessions.count - 1)
    }
}

struct TerminalView: View {
    @ObservedObject var workspace: TerminalWorkspace
    @ObservedObject private var settings = AppSettings.shared
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            SessionPane(session: workspace.current)
                .id(workspace.current.id)
        }
        .background(settings.palette.background)
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }

    private var tabBar: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(workspace.sessions.enumerated()), id: \.element.id) { index, session in
                        tabChip(index: index, session: session)
                    }
                }
                .padding(.horizontal, 8)
            }
            Button { workspace.newTab() } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(settings.palette.foreground)
                    .frame(width: 30, height: 26)
            }
            .buttonStyle(.plain)
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(settings.palette.foreground)
                    .frame(width: 30, height: 26)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 8)
        }
        .padding(.vertical, 5)
        .background(settings.palette.background.opacity(0.6))
    }

    private func tabChip(index: Int, session: TerminalSession) -> some View {
        let isSelected = index == workspace.selected
        return HStack(spacing: 6) {
            Text(session.title)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(isSelected ? settings.palette.foreground : settings.palette.gray)
            if workspace.sessions.count > 1 {
                Button { workspace.closeTab(index) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(settings.palette.gray)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isSelected ? settings.palette.foreground.opacity(0.12) : settings.palette.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture { workspace.selected = index }
    }
}

struct SessionPane: View {
    @ObservedObject var session: TerminalSession
    @ObservedObject private var settings = AppSettings.shared
    @FocusState private var inputFocused: Bool
    @State private var input = ""
    @State private var passwordInput = ""

    private var font: Font { .system(size: CGFloat(settings.terminalTextSize), design: .monospaced) }
    private var palette: ANSIPalette { settings.palette }

    private var suggestions: [String] {
        guard !input.isEmpty, session.pendingSSHPassword == nil,
              !session.isConnectingSSH else { return [] }
        return Array(session.completions(for: input).prefix(30))
    }

    var body: some View {
        VStack(spacing: 0) {
            StatusBar(session: session)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(session.blocks) { block in
                            blockView(block)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        promptLine
                            .id("inputline")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .textSelection(.enabled)
                }
                .modifier(ScrollDismissKeyboardModifier())
                .contentShape(Rectangle())
                .onTapGesture { inputFocused = true }
                .onChange(of: session.blocks.count) { _ in scrollToInput(proxy) }
                .onChange(of: session.pendingSSHPassword?.host) { _ in
                    passwordInput = ""
                    inputFocused = true
                }
                .onChange(of: inputFocused) { focused in if focused { scrollToInput(proxy) } }
                .onAppear {
                    inputFocused = true
                    scrollToInput(proxy)
                }
            }
        }
        .background(palette.background)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { keyboardBar } }
    }

    private func scrollToInput(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.12)) {
            proxy.scrollTo("inputline", anchor: .bottom)
        }
    }

    // inline prompt where you type commands

    @ViewBuilder
    private var promptLine: some View {
        if let request = session.pendingSSHPassword {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(request.username)@\(request.host)'s password: ")
                    .font(font)
                    .foregroundStyle(palette.green)
                SecureField("", text: $passwordInput)
                    .font(font)
                    .foregroundStyle(palette.foreground)
                    .tint(palette.green)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .submitLabel(.go)
                    .focused($inputFocused)
                    .onSubmit { submitPassword(request) }
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(session.prompt)
                    .font(font)
                    .foregroundStyle(palette.green)
                TextField("", text: $input)
                    .font(font)
                    .foregroundStyle(palette.foreground)
                    .tint(palette.green)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .submitLabel(.go)
                    .focused($inputFocused)
                    .disabled(session.isConnectingSSH)
                    .onSubmit(run)
                    .modifier(KeyboardHistoryModifier(
                        onUp: recallPrevious, onDown: recallNext, onTab: complete))
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: TerminalBlock) -> some View {
        switch block.kind {
        case .input:
            (Text(block.prompt ?? "").foregroundColor(palette.green)
             + Text(block.text).foregroundColor(palette.foreground))
                .font(font)
                .textSelection(.enabled)
        case .output, .banner:
            Text(ANSIRenderer.render(block.text.hasSuffix("\n")
                                     ? String(block.text.dropLast()) : block.text,
                                     font: font, palette: palette))
                .textSelection(.enabled)
        }
    }

    private var keyboardBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                barKey("control", "chevron.up", action: recallPrevious)
                barKey("control", "chevron.down", action: recallNext)
                barKey("control", "arrow.right.to.line", action: complete)
                Divider().frame(height: 18)
                modifierLabel("ctrl", action: { sendSpecial("\u{01}") })
                modifierLabel("opt", action: { sendSpecial("\u{1B}") })
                Divider().frame(height: 18)
                barKey("arrow", "arrow.up", action: { sendSpecial("\u{1B}[A") })
                barKey("arrow", "arrow.down", action: { sendSpecial("\u{1B}[B") })
                barKey("arrow", "arrow.right", action: { sendSpecial("\u{1B}[C") })
                barKey("arrow", "arrow.left", action: { sendSpecial("\u{1B}[D") })
                Divider().frame(height: 18)
                ForEach(suggestions, id: \.self) { s in
                    Button { apply(s) } label: {
                        Text(s)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(palette.cyan)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(palette.cyan.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                }
                if suggestions.isEmpty {
                    ForEach(["/", "-", "~", "|", ">", "*", "."], id: \.self) { ch in
                        Button { input += ch } label: {
                            Text(ch)
                                .font(.system(size: 15, design: .monospaced))
                                .foregroundStyle(palette.foreground)
                                .frame(minWidth: 24)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func barKey(_ kind: String, _ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(palette.foreground)
                .frame(minWidth: 28)
        }
        .buttonStyle(.plain)
    }

    private func modifierLabel(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.foreground)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(palette.foreground.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }

    private func sendSpecial(_ sequence: String) {
        if session.hasInteractiveSSH {
            session.sendToInteractiveSSH(sequence)
        } else {
            input += sequence
        }
    }

    private func run() {
        let line = input
        input = ""
        session.submit(line)
        inputFocused = true
    }

    private func submitPassword(_ request: SSHRequest) {
        let password = passwordInput
        passwordInput = ""
        session.completeSSHLogin(password: password)
        inputFocused = true
    }

    private func recallPrevious() {
        if let prev = session.historyPrevious(current: input) { input = prev }
    }

    private func recallNext() {
        if let next = session.historyNext() { input = next }
    }

    private func complete() {
        let matches = session.completions(for: input)
        guard !matches.isEmpty else { return }
        if matches.count == 1 { apply(matches[0]) }
        else if let common = longestCommonPrefix(matches), !common.isEmpty { apply(common) }
    }

    private func apply(_ value: String) {
        if let spaceIndex = input.lastIndex(of: " ") {
            input = String(input[...spaceIndex]) + value
        } else {
            input = value
        }
    }

    private func longestCommonPrefix(_ strings: [String]) -> String? {
        guard var prefix = strings.first else { return nil }
        for s in strings.dropFirst() {
            while !s.hasPrefix(prefix) {
                prefix = String(prefix.dropLast())
                if prefix.isEmpty { return nil }
            }
        }
        return prefix
    }
}

// hardware keyboard arrow keys and tab for history/completion
private struct KeyboardHistoryModifier: ViewModifier {
    let onUp: () -> Void
    let onDown: () -> Void
    let onTab: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.onKeyPress { press in
                switch press.key {
                case .upArrow:   onUp(); return .handled
                case .downArrow: onDown(); return .handled
                case .tab:       onTab(); return .handled
                default:         return .ignored
                }
            }
        } else {
            content
        }
    }
}

private struct ScrollDismissKeyboardModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollDismissesKeyboard(.interactively)
        } else {
            content
        }
    }
}
