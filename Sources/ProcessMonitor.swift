import Darwin
import Foundation

struct ProcessEntry {
    let pid: pid_t
    let ppid: pid_t
    let comm: String
    let tdev: Int32
}

enum ProcessMonitor {
    static func matchesInteractiveCodex(comm: String, tdev: Int32) -> Bool {
        tdev != -1 && comm == "codex"
    }

    private static func isMultiplexer(_ comm: String) -> Bool {
        comm == "tmux" || comm.hasPrefix("tmux") || comm == "screen" || comm == "zellij"
    }

    static func isCodexActive(inTerminalPID terminalPID: pid_t, processes: [ProcessEntry]) -> Bool {
        let codexProcs = processes.filter { matchesInteractiveCodex(comm: $0.comm, tdev: $0.tdev) }
        guard !codexProcs.isEmpty else { return false }

        var parentOf: [pid_t: pid_t] = [:]
        var commOf: [pid_t: String] = [:]
        parentOf.reserveCapacity(processes.count)
        commOf.reserveCapacity(processes.count)
        for entry in processes {
            parentOf[entry.pid] = entry.ppid
            commOf[entry.pid] = entry.comm
        }

        func hasAncestor(_ target: pid_t, from pid: pid_t) -> Bool {
            var cur = pid
            var hops = 0
            while hops < 32 {
                if cur == target { return true }
                guard let parent = parentOf[cur], parent > 1, parent != cur else { return false }
                cur = parent
                hops += 1
            }
            return false
        }

        func isUnderMultiplexer(_ pid: pid_t) -> Bool {
            var cur = pid
            var hops = 0
            while hops < 32 {
                guard let parent = parentOf[cur], parent > 1, parent != cur else { return false }
                if let name = commOf[parent], isMultiplexer(name) {
                    return true
                }
                cur = parent
                hops += 1
            }
            return false
        }

        for proc in codexProcs {
            if hasAncestor(terminalPID, from: proc.pid) {
                return true
            }
        }

        if codexProcs.contains(where: { isUnderMultiplexer($0.pid) }) {
            for entry in processes where entry.tdev != -1 && isMultiplexer(entry.comm) {
                if hasAncestor(terminalPID, from: entry.pid) {
                    return true
                }
            }
        }
        return false
    }

    static func isInteractiveCodexRunning(inTerminalPID terminalPID: pid_t) -> Bool {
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
        var entries: [ProcessEntry] = []
        entries.reserveCapacity(returned)
        for i in 0..<returned {
            let entry = processes[i]
            let comm = withUnsafeBytes(of: entry.kp_proc.p_comm) { raw -> String in
                let bytes = raw.prefix { $0 != 0 }
                return String(decoding: bytes, as: UTF8.self)
            }
            entries.append(ProcessEntry(
                pid: entry.kp_proc.p_pid,
                ppid: entry.kp_eproc.e_ppid,
                comm: comm,
                tdev: entry.kp_eproc.e_tdev
            ))
        }
        return isCodexActive(inTerminalPID: terminalPID, processes: entries)
    }
}
