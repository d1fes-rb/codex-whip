import Darwin
import Foundation

enum ProcessMonitor {
    static func matchesInteractiveCodex(comm: String, tdev: Int32) -> Bool {
        tdev != -1 && comm == "codex"
    }

    static func isInteractiveCodexRunning() -> Bool {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
        var byteCount = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &byteCount, nil, 0) == 0,
              byteCount > 0 else {
            return false
        }

        let stride = MemoryLayout<kinfo_proc>.stride
        let count = byteCount / stride + 16
        var processes = [kinfo_proc](repeating: kinfo_proc(), count: count)
        var actualSize = count * stride
        guard sysctl(&mib, UInt32(mib.count), &processes, &actualSize, nil, 0) == 0 else {
            return false
        }

        let returned = actualSize / stride
        for i in 0..<returned {
            let entry = processes[i]
            let tdev = entry.kp_eproc.e_tdev
            guard tdev != -1 else { continue }
            let comm = withUnsafeBytes(of: entry.kp_proc.p_comm) { raw -> String in
                let bytes = raw.prefix { $0 != 0 }
                return String(decoding: bytes, as: UTF8.self)
            }
            if matchesInteractiveCodex(comm: comm, tdev: tdev) {
                return true
            }
        }
        return false
    }
}
