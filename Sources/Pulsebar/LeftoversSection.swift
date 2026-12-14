import PulsebarKit
import SwiftUI

struct LeftoversSection: View {
  let groups: [LeftoverGroup]
  let survivors: Int
  let isStopping: Bool
  let stop: () -> Void

  @State private var isExpanded = false
  @State private var isConfirming = false

  private static let listHeight: CGFloat = 160
  private let home = FileManager.default.homeDirectoryForCurrentUser.path

  private var processCount: Int { groups.map(\.processes.count).reduce(0, +) }
  private var memory: UInt64 { groups.map(\.memory).reduce(0, +) }
  private var countText: String {
    processCount == 1 ? "1 leftover process" : "\(processCount) leftover processes"
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: AppColumns.spacing) {
        summaryButton
        Spacer(minLength: 4)
        actions
      }
      Text(caption)
        .font(.caption)
        .foregroundStyle(survivors > 0 ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
        .lineLimit(1)
        .truncationMode(.tail)
        .padding(.leading, AppColumns.disclosureWidth + AppColumns.gap)
      if isExpanded {
        ScrollView {
          VStack(alignment: .leading, spacing: 4) {
            ForEach(groups, id: \.directory) { group in
              LeftoverGroupRows(group: group, home: home)
            }
          }
        }
        .frame(maxHeight: Self.listHeight)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.horizontal, AppColumns.inset)
    .onChange(of: isStopping) { _, stopping in
      if !stopping { isConfirming = false }
    }
  }

  private var summaryButton: some View {
    Button {
      isExpanded.toggle()
    } label: {
      HStack(spacing: AppColumns.gap) {
        Image(systemName: "chevron.right")
          .font(.system(size: 9, weight: .semibold))
          .foregroundStyle(.secondary)
          .rotationEffect(.degrees(isExpanded ? 90 : 0))
          .frame(width: AppColumns.disclosureWidth)
        Image(systemName: "exclamationmark.triangle.fill")
          .foregroundStyle(.orange)
        Text(countText)
        Text("· \(Format.appMemory(memory))").foregroundStyle(.secondary)
      }
      .font(.callout)
      .monospacedDigit()
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help(isExpanded ? "Hide leftover processes" : "Show leftover processes")
    .accessibilityLabel(
      "\(countText), \(Format.appMemory(memory)), from deleted folders"
    )
    .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    .accessibilityAction(named: "Stop all") { isConfirming = true }
  }

  @ViewBuilder private var actions: some View {
    if isStopping {
      Text("Stopping…").font(.callout).foregroundStyle(.secondary)
    } else if isConfirming {
      HStack(spacing: AppColumns.spacing) {
        Text("Stop \(processCount)?").font(.callout)
        Button("Cancel") { isConfirming = false }
          .keyboardShortcut(.cancelAction)
        Button("Stop", role: .destructive, action: stop)
      }
      .buttonStyle(.link)
      .font(.callout)
    } else {
      Button("Stop all") { isConfirming = true }
        .buttonStyle(.link)
        .font(.callout)
        .help("Send a normal quit signal to every leftover process")
    }
  }

  private var caption: String {
    if survivors > 0 {
      return survivors == 1
        ? "1 didn't stop — check it in Activity Monitor"
        : "\(survivors) didn't stop — check them in Activity Monitor"
    }
    let folders = groups.map { group in
      let name = group.directory.split(separator: "/").last.map(String.init) ?? group.directory
      return "\(name) (\(group.processes.count))"
    }
    return "Folder deleted: " + folders.joined(separator: ", ")
  }
}

private struct LeftoverGroupRows: View {
  let group: LeftoverGroup
  let home: String

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(PathAbbreviation.short(group.directory, home: home))
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .truncationMode(.middle)
      ForEach(group.processes, id: \.id) { process in
        HStack(spacing: AppColumns.spacing) {
          HStack(spacing: 3) {
            Text(process.command).lineLimit(1).truncationMode(.tail)
            if let started = process.started {
              Text("· \(Format.uptime(since: started))").foregroundStyle(.secondary).fixedSize()
            }
          }
          Spacer(minLength: 4)
          Text(Format.appMemory(process.memory))
            .frame(width: AppColumns.memoryWidth, alignment: .trailing)
        }
        .font(.subheadline)
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          [
            process.command, process.started.map { "up \(Format.uptime(since: $0))" },
            "\(Format.appMemory(process.memory)) memory",
          ].compactMap { $0 }.joined(separator: ", "))
      }
    }
    .padding(.leading, AppColumns.disclosureWidth + AppColumns.gap)
  }
}
