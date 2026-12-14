import Foundation

public struct LeftoverProcess: Equatable, Sendable {
  public let id: ProcessID
  public let command: String
  public let directory: String
  public let memory: UInt64
  public let started: Date?

  public init(id: ProcessID, command: String, directory: String, memory: UInt64, started: Date?) {
    self.id = id
    self.command = command
    self.directory = directory
    self.memory = memory
    self.started = started
  }
}

public struct LeftoverGroup: Equatable, Sendable {
  public let directory: String
  public let processes: [LeftoverProcess]

  public var memory: UInt64 { processes.map(\.memory).reduce(0, +) }
}

public enum Leftovers {
  private static let interpreters: Set<String> = [
    "node", "bun", "deno", "python", "python3", "ruby",
  ]

  public static func isAbandoned(
    directory: String, home: String, exists: (String) -> Bool
  ) -> Bool {
    directory.hasPrefix(home + "/.Trash/") || !exists(directory)
  }

  public static func command(arguments: [String]) -> String {
    let words = arguments.map { shortened($0.trimmingCharacters(in: .whitespaces)) }
    guard words.count > 1, interpreters.contains(words[0]), !words[1].hasPrefix("-") else {
      return words.joined(separator: " ")
    }
    return words.dropFirst().joined(separator: " ")
  }

  public static func groups(_ processes: [LeftoverProcess]) -> [LeftoverGroup] {
    Dictionary(grouping: processes, by: \.directory)
      .map { directory, members in
        LeftoverGroup(
          directory: directory,
          processes: members.sorted { lhs, rhs in
            lhs.memory == rhs.memory ? lhs.id.pid < rhs.id.pid : lhs.memory > rhs.memory
          })
      }
      .sorted { lhs, rhs in
        lhs.memory == rhs.memory ? lhs.directory < rhs.directory : lhs.memory > rhs.memory
      }
  }

  private static func shortened(_ argument: String) -> String {
    guard !argument.hasPrefix("-"), !argument.contains(" "), argument.contains("/") else {
      return argument
    }
    return argument.split(separator: "/").last.map(String.init) ?? argument
  }
}
