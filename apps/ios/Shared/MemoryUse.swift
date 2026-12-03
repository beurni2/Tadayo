import Darwin
import TadayoCore
import os

/// The process's memory as the system counts it, for spike S2's log
/// (`docs/plans/ios-b2-spike-photo.md` section 2): its physical footprint, the most that has been
/// since the process started (`task_info`'s `TASK_VM_INFO`), and what the system still allows it
/// before ending it (`os_proc_available_memory`, iOS 13 and later; 0 where no limit is given, as
/// in the simulator). Numbers only.
enum MemoryUse {
    /// A reading now, for `mark`, with the conversion's own peak when it was sampled, or nil if
    /// the system doesn't give one.
    static func read(at mark: ShareTimings.Mark, sampledPeak: Int? = nil) -> ShareTimings.Memory? {
        guard let info = vmInfo() else { return nil }
        return ShareTimings.Memory(
            mark: mark, inUse: Int(clamping: info.phys_footprint),
            peak: Int(clamping: info.ledger_phys_footprint_peak), sampledPeak: sampledPeak,
            available: Int(clamping: os_proc_available_memory()))
    }

    /// The physical footprint now, in bytes, for a `PeakSampler`.
    static func footprint() -> Int? {
        vmInfo().map { Int(clamping: $0.phys_footprint) }
    }

    private static func vmInfo() -> task_vm_info_data_t? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        // The task's own port, without the global `mach_task_self_` (shared mutable state to
        // Swift 6): the trap adds a reference to it, given back once the call is done.
        let task = task_self_trap()
        defer { mach_port_deallocate(task, task) }
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(task, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info : nil
    }
}
