import SwiftUI

struct ClearSwordView: View {
    @ObservedObject var runner = ClearSwordRunner.shared
    let version: IOSVersion
    let onComplete: () -> Void

    private var supported: Bool {
        ClearSwordMethod().supports(version)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            logArea
            Spacer()
            actionArea
                .padding(.horizontal)
                .padding(.bottom, 20)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack {
            Text("clearsword")
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
            Spacer()
            Text("iOS \(version.description)")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.gray)
        }
        .padding()
    }

    private var logArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(runner.logs.enumerated()), id: \.offset) { i, line in
                        Text(line)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(lineColor(line))
                            .id(i)
                    }
                }
                .padding(.horizontal)
            }
            .onChange(of: runner.logs.count) { _ in
                if let last = runner.logs.indices.last {
                    withAnimation(.none) {
                        proxy.scrollTo(last, anchor: .bottom)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func lineColor(_ line: String) -> Color {
        if line.hasPrefix("FAILED") || line.hasPrefix("[err]") { return .red }
        if line.hasPrefix("[sbx]") { return .yellow }
        return .green
    }

    @ViewBuilder
    private var actionArea: some View {
        switch runner.state {
        case .idle:
            Button(action: { runner.start() }) {
                Text("Start ClearSword")
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(supported ? .green : .gray)
            .disabled(!supported)

            if !supported {
                Text("iOS \(version.description) is not supported by clearsword")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.gray)
                    .padding(.top, 8)
            }

        case .running:
            Text("running...")
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(.yellow)
                .padding(.vertical, 14)

        case .succeeded:
            Button(action: onComplete) {
                Text("Continue to Terminal")
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

        case .failed(let msg):
            VStack(spacing: 8) {
                Text(msg)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                Button(action: { runner.reset() }) {
                    Text("Retry")
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
            .padding(.vertical, 14)
        }
    }
}
