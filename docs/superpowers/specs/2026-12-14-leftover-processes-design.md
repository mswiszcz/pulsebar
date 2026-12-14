---
tags: [spec, pulsebar, processes]
date: 2026-12-14
status: implemented
---

# Leftover processes

Show processes that outlived the folder they were started in, and stop them in one click.

## Intent

| | |
| --- | --- |
| Why | Agent sessions start dev servers (`vite`, `vite preview`, `astro dev`, `tsx watch`, `tsc`) in a git worktree, then delete the worktree without stopping them. On 2026-12-14 there were 31 such processes, 12–32 days old, in 52 `node` processes total |
| Who | The same single developer, many parallel agent sessions |
| Success | Opening the panel shows that leftovers exist, how many and how much memory; **Stop all** clears them |

### Decided

- Rule: a **leftover** is one of the user's processes whose **working directory no longer exists** or sits in `~/.Trash` (worktrees removed with `trash` keep a valid path). Any executable (`node`, `npm`, `tsc`, `esbuild`, `python`…). No parent-pid rule: orphans with ppid 1 also include `dnsmasq`, `ssh-agent`, `sbx`, `adb`.
- Surface: **panel only**, and only when there are leftovers. Menu bar label and notifications unchanged.
- Action: **Stop all** behind an inline confirmation ("Stop 31?" Cancel / Stop), sends `SIGTERM`. Nothing is force-killed; anything still alive after 5 s is reported.
- Detection: a **separate scan every 30 s** on its own task, not part of the 2 s sampler.

## Approaches

| | Trade-off | |
| --- | --- | --- |
| Separate 30 s scan | Up to 30 s stale; zero cost on the 2 s sampler | **Picked** |
| Inside the 2 s sampler | Fresh, but extra syscalls every sample for something that changes over days | |
| Only while the panel is open | Cheapest, but rules out any future menu bar hint | |

## Design

### Kit (`PulsebarKit`)

- `LeftoverScanner`: lists all pids, reads each working directory with `proc_pidinfo(PROC_PIDVNODEPATHINFO)` (the kernel keeps the old path of a deleted directory), keeps those where the path does not exist. Per leftover: `ProcessID`, executable name, short command (`ProcessRole`-style label from procargs, e.g. `vite preview --port 4740`), former working directory, memory footprint, start date.
- Directory existence is the one injected boundary, so the grouping/filtering logic is testable without real processes.
- `Leftovers` summary: count, total memory, grouped by former directory (sorted by memory).

### App (`Pulsebar`)

- `StatsStore` runs the scan every 30 s and 5 s after **Stop all**; result lives on `PanelModel`.
- Panel: one line below the apps list, above the footer, hidden when there are none.

```
──────────────────────────────────────────────
⚠ 31 leftover processes · 1.4 GB        Stop all ›
  folder deleted: ~/decima/chat-typography (6), ~/swf/author-box (2) …
──────────────────────────────────────────────
```

  Clicking the line expands the full list (directory → processes with command, memory, uptime), same pattern as app rows.
- **Stop all** confirmation: "Stop 31 processes whose folders were deleted? They get a normal quit signal." Then `kill(pid, SIGTERM)` per `ProcessID`, skipping any pid whose start time no longer matches (pid reuse). After 5 s, rescan; survivors show "N didn't stop".
- VoiceOver: the line reads "31 leftover processes, 1.4 GB, from deleted folders", with an action **Stop all**.

## Non-goals

- Automatic stopping, notifications, menu bar badge.
- Detecting orphans whose folder still exists.
- Other users' or root processes (Pulsebar can't see them anyway).

## Left to the builder

- Exact copy, spacing and colours within the design contract (semantic orange for the warning glyph).
- Tests: grouping/sorting/summary, pid-reuse skip, survivor reporting. README section and Layout table update.
