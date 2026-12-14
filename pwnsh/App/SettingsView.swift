import SwiftUI

struct SettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss

    @State private var iconError: String?

    private let detectedVersion = IOSVersion.current()

    var body: some View {
        NavigationView {
            Form {
                themeSection
                fontSection
                iconSection
                modeSection
                accessSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var themeSection: some View {
        Section("Theme") {
            ForEach(ANSIPalette.all) { palette in
                Button {
                    settings.selectTheme(palette.id)
                } label: {
                    HStack(spacing: 12) {
                        swatch(palette)
                        Text(palette.name)
                            .foregroundStyle(.primary)
                        Spacer()
                        if settings.themeID == palette.id {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                        }
                    }
                }
            }
        }
    }

    private func swatch(_ p: ANSIPalette) -> some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(p.background)
            .frame(width: 44, height: 28)
            .overlay(
                HStack(spacing: 2) {
                    Text(">")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.green)
                    Text("_")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(p.foreground)
                }
            )
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.12)))
    }
    
    private var fontSection: some View {
        Section("Terminal Font") {
            Stepper("Font Size: \(settings.terminalTextSize)", value: $settings.terminalTextSize, in: 8...32)
        }
    }

    private var iconSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(AppIconOption.options) { option in
                        iconChoice(option)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("App Icon")
        } footer: {
            if let iconError {
                Text(iconError).foregroundStyle(.red)
            }
        }
    }

    private func iconChoice(_ option: AppIconOption) -> some View {
        let selected = settings.currentIcon.id == option.id
        return Button {
            settings.selectIcon(option) { error in
                iconError = error.map { "Couldn't set icon: \($0.localizedDescription)" }
            }
        } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 13)
                    .fill(Color(red: 0.07, green: 0.08, blue: 0.10))
                    .frame(width: 56, height: 56)
                    .overlay(
                        HStack(spacing: 1) {
                            Text(">").foregroundStyle(option.accent)
                            Text("_").foregroundStyle(.white.opacity(0.7))
                        }
                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13)
                            .strokeBorder(selected ? Color.accentColor : .white.opacity(0.12),
                                          lineWidth: selected ? 2 : 1)
                    )
                Text(option.displayName)
                    .font(.caption)
                    .foregroundStyle(selected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private var modeSection: some View {
        Section {
            Picker("Mode", selection: Binding(
                get: { settings.terminalMode },
                set: { settings.terminalMode = $0 }
            )) {
                Text("Normal").tag(TerminalMode.normal)
                Text("Elevated").tag(TerminalMode.elevated)
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Terminal Mode")
        } footer: {
            Text("Normal is a regular sandboxed terminal (files, ping, ssh). " +
                 "Elevated uses the access-method paths and needs a device " +
                 "those methods work on. Switching reloads the session.")
        }
    }

    private var accessSection: some View {
        Section {
            Picker("Method", selection: Binding(
                get: { settings.accessOverrideID ?? "" },
                set: { settings.accessOverrideID = $0.isEmpty ? nil : $0 }
            )) {
                Text("Auto (recommended)").tag("")
                ForEach(MethodRegistry.shared.methods, id: \.id) { method in
                    Text(method.name).tag(method.id)
                }
            }
            .pickerStyle(.menu)
        } header: {
            Text("Access Method")
        } footer: {
            Text(accessFooter)
        }
    }

    private var accessFooter: String {
        let auto = MethodRegistry.shared.resolve(for: detectedVersion)?.primary.name ?? "none"
        var s = "Auto-detected for iOS \(detectedVersion.description): \(auto). "
        s += "Override only if detection is wrong; changing it reloads the session."
        return s
    }

    private var aboutSection: some View {
        Section("About") {
            HStack { Text("Version"); Spacer(); Text("1.2.0").foregroundColor(.secondary) }
            HStack { Text("iOS"); Spacer(); Text(detectedVersion.detailedDescription).foregroundColor(.secondary) }
            if let model = MobileGestalt.copyAnswer("ProductType") {
                HStack { Text("Device"); Spacer(); Text(model).foregroundColor(.secondary) }
            }
            Link("project on GitHub",
                 destination: URL(string: "https://github.com/alolaxd/pwnsh")!)
        }
    }
}
