import Darwin
import Foundation

/// Memory figures that match Activity Monitor's "Memory" column (physical footprint).
enum MemoryUsage {
    /// Bolo's own footprint in bytes: app, audio, and any model loaded in-process (Parakeet).
    static func current() -> UInt64? {
        footprint(pid: getpid())
    }

    /// Total footprint of Apple's on-device speech service (`localspeechrecognition`), which
    /// runs SpeechAnalyzer outside Bolo. Shared with any other app using Apple Speech.
    static func appleSpeechService() -> UInt64 {
        pids(named: "localspeechrecognition").compactMap(footprint(pid:)).reduce(0, +)
    }

    static func footprint(pid: pid_t) -> UInt64? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        return result == 0 ? info.ri_phys_footprint : nil
    }

    private static func pids(named name: String) -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 32)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard filled > 0 else { return [] }
        let uid = getuid()
        return pids.prefix(Int(filled)).filter { pid in
            guard pid > 0 else { return false }
            var buffer = [CChar](repeating: 0, count: 64)
            proc_name(pid, &buffer, UInt32(buffer.count))
            guard String(cString: buffer) == name else { return false }
            // Only the user's own instances; system ones can't be read anyway.
            var info = proc_bsdshortinfo()
            let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
            return proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size && info.pbsi_uid == uid
        }
    }

    /// "140 MB", "1.2 GB".
    static func format(_ bytes: UInt64) -> String {
        let mb = Double(bytes) / 1_048_576
        return mb >= 1024 ? String(format: "%.1f GB", mb / 1024) : "\(Int(mb.rounded())) MB"
    }
}
