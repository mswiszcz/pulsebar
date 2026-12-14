import Foundation
import PulsebarKit
import Testing

struct LeftoversTests {
  private let home = "/Users/dev"

  private func process(
    _ pid: Int32, in directory: String, memory: UInt64, command: String = "vite"
  ) -> LeftoverProcess {
    LeftoverProcess(
      id: ProcessID(pid: pid, startTime: UInt64(pid) * 10), command: command,
      directory: directory, memory: memory, started: nil)
  }

  @Test func missingDirectoryIsAbandoned() {
    #expect(
      Leftovers.isAbandoned(directory: "/Users/dev/gone", home: home, exists: { _ in false }))
  }

  @Test func existingDirectoryIsKept() {
    #expect(
      !Leftovers.isAbandoned(directory: "/Users/dev/app", home: home, exists: { _ in true }))
  }

  @Test func trashedDirectoryIsAbandoned() {
    #expect(
      Leftovers.isAbandoned(
        directory: "/Users/dev/.Trash/feature 22.14.03", home: home, exists: { _ in true }))
  }

  @Test func trashSiblingIsKept() {
    #expect(
      !Leftovers.isAbandoned(
        directory: "/Users/dev/.Trashcan/x", home: home, exists: { _ in true }))
  }

  @Test(arguments: [
    (
      ["node", "/w/ui/node_modules/.bin/vite", "--port", "5199", "--strictPort"],
      "vite --port 5199 --strictPort"
    ),
    (
      ["/opt/homebrew/opt/node@24/bin/node", "node_modules/.bin/vite", "preview"],
      "vite preview"
    ),
    (["node", "--import", "tsx", "src/main.ts"], "node --import tsx main.ts"),
    (["npm exec vite --port 1511     "], "npm exec vite --port 1511"),
    (
      ["npm exec vite --config preview/vite.config.mjs"],
      "npm exec vite --config preview/vite.config.mjs"
    ),
    (["/usr/bin/python3", "-m", "http.server"], "python3 -m http.server"),
    (["tsc", "--outDir=/tmp/out"], "tsc --outDir=/tmp/out"),
  ])
  func commandDropsInterpreterAndPaths(arguments: [String], command: String) {
    #expect(Leftovers.command(arguments: arguments) == command)
  }

  @Test func commandOfEmptyArgumentsIsEmpty() {
    #expect(Leftovers.command(arguments: []).isEmpty)
  }

  @Test func groupsByDirectoryByMemory() {
    let groups = Leftovers.groups([
      process(1, in: "/w/a", memory: 10),
      process(2, in: "/w/b", memory: 50),
      process(3, in: "/w/a", memory: 30),
    ])
    #expect(groups.map(\.directory) == ["/w/b", "/w/a"])
    #expect(groups[1].processes.map(\.id.pid) == [3, 1])
    #expect(groups[1].memory == 40)
  }

  @Test func groupsTieBreakByName() {
    let groups = Leftovers.groups([
      process(1, in: "/w/b", memory: 10), process(2, in: "/w/a", memory: 10),
    ])
    #expect(groups.map(\.directory) == ["/w/a", "/w/b"])
  }

  @Test func groupsOfNothingIsEmpty() {
    #expect(Leftovers.groups([]).isEmpty)
  }
}
