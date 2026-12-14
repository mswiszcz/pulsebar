import Darwin
import Foundation

struct ProcessSampler {
  private static let largeAppMinimum: UInt64 = 100 * 1_048_576
  private static let detailLimit = 5

  private let secondsPerTick: Double
  private let coreCount = Double(ProcessInfo.processInfo.activeProcessorCount)
  private let home = FileManager.default.homeDirectoryForCurrentUser.path
  private var previousTicks: [ProcessID: UInt64] = [:]
  private var previousTime: Double?
  private var identities = ProcessCache<AppIdentity>()
  private var roles = ProcessCache<String>()
  private var startDates = ProcessCache<Date>()

  init() {
    var timebase = mach_timebase_info()
    mach_timebase_info(&timebase)
    secondsPerTick = Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000
  }

  mutating func sample(at time: Double, includeDetails: Bool) -> ProcessSnapshot {
    let interval = time - (previousTime ?? time)
    var processes: [ProcessUsage] = []
    var currentTicks: [ProcessID: UInt64] = [:]

    for pid in ProcessLookup.allPIDs() {
      guard let usage = ProcessLookup.resourceUsage(pid) else { continue }
      let id = ProcessID(pid: pid, startTime: usage.ri_proc_start_abstime)
      let ticks = usage.ri_user_time + usage.ri_system_time
      currentTicks[id] = ticks
      let app =
        previousTicks[id] == nil
        ? Self.identity(pid) : identities.value(for: id) { Self.identity(pid) }
      guard let app else { continue }
      let ticksPerSecond = CounterRate.perSecond(
        previous: previousTicks[id], current: ticks, interval: interval)
      processes.append(
        ProcessUsage(
          id: id, app: app, memory: usage.ri_phys_footprint,
          cpuShare: ticksPerSecond.map { $0 * secondsPerTick / coreCount }))
    }

    previousTicks = currentTicks
    previousTime = time
    identities.retain(Set(currentTicks.keys))
    let all = TopApps.aggregate(processes)
    let culprits = TopApps.culprits(all, byMemory: 6, byCPU: 3)
    return ProcessSnapshot(
      apps: culprits,
      largeApps: MemoryGrowth.snapshot(all, minimum: Self.largeAppMinimum),
      details: includeDetails ? details(for: culprits, in: processes) : [:]
    )
  }

  private mutating func details(
    for apps: [AppUsage], in processes: [ProcessUsage]
  ) -> [AppIdentity: [ProcessDetail]] {
    var details: [AppIdentity: [ProcessDetail]] = [:]
    var seen: Set<ProcessID> = []
    for usage in apps {
      details[usage.app] = TopApps.topProcesses(processes, of: usage.app, limit: Self.detailLimit)
        .map { process in
          seen.insert(process.id)
          return ProcessDetail(
            id: process.id,
            label: label(for: process),
            memory: process.memory,
            cpuShare: process.cpuShare,
            started: startDates.value(for: process.id) {
              ProcessLookup.startDate(process.id.pid)
            }
          )
        }
    }
    roles.retain(seen)
    startDates.retain(seen)
    return details
  }

  private mutating func label(for process: ProcessUsage) -> String {
    if process.app.bundlePath == nil {
      return ProcessLookup.workingDirectory(process.id.pid).map {
        PathAbbreviation.short($0, home: home)
      } ?? process.app.name
    }
    return roles.value(for: process.id) { Self.role(process.id.pid) } ?? process.app.name
  }

  private static func role(_ pid: pid_t) -> String? {
    ProcessLookup.withProcArgs(pid) { bytes in
      ProcessArguments.executablePath(fromProcArgs: bytes).map { path in
        ProcessRole.name(
          arguments: ProcessArguments.arguments(fromProcArgs: bytes), executablePath: path)
      }
    }
  }

  private static func identity(_ pid: pid_t) -> AppIdentity? {
    (ProcessLookup.launchPath(pid) ?? ProcessLookup.resolvedPath(pid))
      .flatMap(AppGrouping.identity(forExecutablePath:))
  }
}
