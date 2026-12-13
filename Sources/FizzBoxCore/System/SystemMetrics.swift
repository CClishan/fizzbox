import Darwin
import Foundation

public final class SystemMetrics: @unchecked Sendable {
    private struct CPUSample {
        var busy: UInt64
        var total: UInt64
    }

    private let lock = NSLock()
    private var previousSample: CPUSample?

    public init() {}

    public func sampleCPUUsage() -> Int {
        guard let sample = readCPU() else { return 0 }

        lock.lock()
        let previous = previousSample
        previousSample = sample
        lock.unlock()

        guard let previous,
              sample.total > previous.total,
              sample.busy >= previous.busy else {
            return 0
        }
        let busyDelta = sample.busy - previous.busy
        let totalDelta = sample.total - previous.total
        guard totalDelta > 0 else { return 0 }
        let percent = (Double(busyDelta) / Double(totalDelta)) * 100
        return max(0, min(100, Int(percent.rounded())))
    }

    private func readCPU() -> CPUSample? {
        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0
        var cpuCount: natural_t = 0
        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )
        guard result == KERN_SUCCESS, let cpuInfo else { return nil }
        defer {
            let size = vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(
                mach_task_self_,
                vm_address_t(UInt(bitPattern: cpuInfo)),
                size
            )
        }

        var busy: UInt64 = 0
        var total: UInt64 = 0
        let statesPerCPU = Int(CPU_STATE_MAX)
        guard Int(cpuInfoCount) >= Int(cpuCount) * statesPerCPU else { return nil }
        for cpu in 0..<Int(cpuCount) {
            let base = cpu * statesPerCPU
            let user = UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_USER)]))
            let system = UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_IDLE)]))
            busy += user + system + nice
            total += user + system + nice + idle
        }
        return CPUSample(busy: busy, total: total)
    }
}
