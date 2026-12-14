import Foundation
import Combine

private func csLogCallback(_ msg: UnsafePointer<CChar>?) {
    guard let msg = msg else { return }
    let str = String(cString: msg)
    DispatchQueue.main.async {
        ClearSwordRunner.shared.logs.append(str)
    }
}

private func sbxLogCallback(_ msg: UnsafePointer<CChar>?) {
    guard let msg = msg else { return }
    let str = String(cString: msg)
    DispatchQueue.main.async {
        ClearSwordRunner.shared.logs.append("[sbx] \(str)")
    }
}

final class ClearSwordRunner: ObservableObject {
    static let shared = ClearSwordRunner()

    @Published var state: State = .idle
    @Published var logs: [String] = []

    enum State: Equatable {
        case idle
        case running
        case succeeded
        case failed(String)
    }

    var isSupported: Bool {
        let v = IOSVersion.current()
        return v >= IOSVersion(17, 0, 0) && v <= IOSVersion(18, 7, 1)
    }

    func start() {
        guard case .idle = state else { return }
        guard isSupported else {
            state = .failed("iOS \(IOSVersion.current()) is not supported")
            return
        }

        state = .running
        logs = []

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.log("initializing clearsword...")

            cs_set_log_callback(csLogCallback)
            sbx_setlogcallback(sbxLogCallback)

            self?.log("running exploit...")
            let result = clearsword_run()

            if result != 0 {
                self?.fail("clearsword_run failed with code \(result)")
                return
            }

            guard ds_is_ready() else {
                self?.fail("exploit completed but kernel r/w not ready")
                return
            }

            ds_compat_init()

            self?.log("kernel r/w acquired, base: 0x\(String(ds_get_kernel_base(), radix: 16))")
            self?.log("escaping sandbox...")

            let proc = ds_get_our_proc()
            guard proc != 0 else {
                self?.fail("failed to locate our process")
                return
            }

            let sbxResult = sbx_escape(proc)
            if sbxResult == 0 {
                DispatchQueue.main.async {
                    self?.state = .succeeded
                    self?.logs.append("sandbox escape succeeded")
                }
            } else {
                self?.fail("sandbox escape failed (code \(sbxResult))")
            }
        }
    }

    func reset() {
        state = .idle
        logs = []
    }

    private func log(_ msg: String) {
        DispatchQueue.main.async { [weak self] in
            self?.logs.append(msg)
        }
    }

    private func fail(_ msg: String) {
        DispatchQueue.main.async { [weak self] in
            self?.state = .failed(msg)
            self?.logs.append("FAILED: \(msg)")
        }
    }
}
