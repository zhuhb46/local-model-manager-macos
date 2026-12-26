import Darwin
import Foundation

enum SystemMetricsService {
    /// Reads real Apple Silicon unified memory stats via Mach `host_statistics64` + disk space.
    static func snapshot(diskPath: String = "/") -> SystemMemorySnapshot {
        var snap = SystemMemorySnapshot()
        snap.totalBytes = ProcessInfo.processInfo.physicalMemory

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let hostPort = mach_host_self()

        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }

        if kr == KERN_SUCCESS {
            let pageSize = UInt64(vm_kernel_page_size)
            let active = UInt64(vmStats.active_count) * pageSize
            let wired = UInt64(vmStats.wire_count) * pageSize
            let compressed = UInt64(vmStats.compressor_page_count) * pageSize
            let free = UInt64(vmStats.free_count) * pageSize
            snap.activeBytes = active
            snap.wiredBytes = wired
            snap.compressedBytes = compressed
            snap.freeBytes = free
            // macOS Activity Monitor "Memory Used" ≈ App(active/internal) + Wired + Compressed
            snap.usedBytes = min(snap.totalBytes, active + wired + compressed)
        }

        let checkPath = FileManager.default.fileExists(atPath: diskPath) ? diskPath : "/"
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: checkPath) {
            snap.diskFreeBytes = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
            snap.diskTotalBytes = (attrs[.systemSize] as? NSNumber)?.int64Value ?? 0
        }

        return snap
    }

    static func localLANIPAddress() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback, let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: current.pointee.ifa_name)
                if name.hasPrefix("en") {
                    var hostBuf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &hostBuf,
                        socklen_t(hostBuf.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    ) == 0 {
                        return String(cString: hostBuf)
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return nil
    }
}
