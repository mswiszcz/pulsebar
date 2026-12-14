import Darwin
import Foundation

public actor LeftoverScanner {
  private let home: String
  private let ownPID = getpid()

  public init(home: String = FileManager.default.homeDirectoryForCurrentUser.path) {
    self.home = home
  }

  public func scan() -> [LeftoverGroup] {
    let files = FileManager.default
    var found: [LeftoverProcess] = []
    for pid in ProcessLookup.allPIDs() where pid != ownPID {
      guard let directory = ProcessLookup.workingDirectory(pid),
        Leftovers.isAbandoned(directory: directory, home: home, exists: files.fileExists(atPath:)),
        let usage = ProcessLookup.resourceUsage(pid)
      else { continue }
      found.append(
        LeftoverProcess(
          id: ProcessID(pid: pid, startTime: usage.ri_proc_start_abstime),
          command: Self.command(pid),
          directory: directory,
          memory: usage.ri_phys_footprint,
          started: ProcessLookup.startDate(pid)))
    }
    return Leftovers.groups(found)
  }

  public func stop(_ ids: [ProcessID]) {
    for id in ids where ProcessLookup.resourceUsage(id.pid)?.ri_proc_start_abstime == id.startTime {
      kill(id.pid, SIGTERM)
    }
  }

  private static func command(_ pid: pid_t) -> String {
    let arguments = ProcessLookup.withProcArgs(pid) { ProcessArguments.arguments(fromProcArgs: $0) }
    if let arguments, !arguments.isEmpty { return Leftovers.command(arguments: arguments) }
    let path = ProcessLookup.resolvedPath(pid) ?? "pid \(pid)"
    return path.split(separator: "/").last.map(String.init) ?? path
  }
}
