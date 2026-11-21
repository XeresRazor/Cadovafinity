import Foundation

/// The CPU time (user plus system) the process has used, in seconds. A browser builds a model on one
/// thread, so the CPU time of a native build is a closer guide to the page's build time than the wall time.
public func processCPUSeconds() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
    return seconds(usage.ru_utime) + seconds(usage.ru_stime)
}
