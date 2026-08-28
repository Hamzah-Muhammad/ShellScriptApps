# HumzeenyStation

One double-click opens a **2x2 grid of Claude Code agents** in a single named Windows Terminal window on the secondary monitor — one pane per repo, each already running `claude`, the PC kept awake for the run.

This is the "workstation" half of the gaming PC: 3-4 agents working in parallel across `C:\Apps` repos while the primary monitor stays free.

## Use

| File | What it is |
|---|---|
| `Start-Agents.exe` | Double-click and go (UAC prompt — Claude on this rig does PC-level work, so agents run elevated) |
| `Start-Agents.ps1` | The PowerShell source the exe was compiled from — audit it here |

Defaults open four agents: `TheEdge`, `Minni`, `ClaudeTrader`, `PrimeInvestingCapital`.

```powershell
.\Start-Agents.ps1                                   # 4 agents, 2x2 grid
.\Start-Agents.ps1 -Repos TheEdge,Minni              # 2 agents side by side
.\Start-Agents.ps1 -Repos TheEdge,TheEdge -Worktree  # 2 isolated worktrees of the same repo
.\Start-Agents.ps1 -Repos PCTuner-Optimization-Tool  # add ONE more pane into the open window
.\Start-Agents.ps1 -DryRun                           # print the wt command line, launch nothing
```

Parameters: `-Repos` (folder names under `C:\Apps`, or absolute paths) · `-Worktree` · `-Command` (default `claude`; e.g. `-Command 'claude --version'` for a smoke test) · `-AwakeHours` (default 8) · `-NoAwake` · `-NoElevate` · `-AppsRoot` · `-Window` (default `HumzeenyStation`).

## How it works

- **One named window** (`wt -w HumzeenyStation`). Re-running adds panes to the same window instead of opening another.
- **Placement** comes from Windows Terminal's own `initialPosition` setting (set to the secondary monitor on this rig) plus `-M` (maximize). `wt --pos` with negative coordinates is not reliable, so it is not used.
- **Grid**: pane 1 `new-tab`, pane 2 `split-pane -V`, pane 3 `move-focus left; split-pane -H`, pane 4 `move-focus right; split-pane -H`. A 5th+ repo opens as a new tab.
- **Each pane** runs `pwsh -NoExit -Command claude --name <repo> [--worktree agent-<repo>]`. `-NoExit` keeps the pane after Claude exits so the last output stays readable. `--name` labels the session in `claude --resume` / `/tasks` lists.
- **Worktrees** (`-Worktree`): each agent gets `claude --worktree agent-<repo>`, i.e. its own checkout under the repo's `.claude/worktrees/` — two agents on the same repo cannot clobber each other's files or branch.
- **Awake**: if PowerToys is installed, `PowerToys.Awake.exe --time-limit <hours*3600> --display-on false` keeps the machine from sleeping (the Balanced plan sleeps after 60 min) while letting the monitors turn off. Long agent runs survive; the PC still sleeps normally afterwards.
- **Elevation**: self-relaunches with `RunAs` when not admin (the exe carries a `requireAdministrator` manifest instead). Pass `-NoElevate` to stay unelevated.

## Side effects / how to revert

- Nothing is installed or changed on disk. Closing the window ends the sessions (Claude Code sessions remain resumable via `claude --resume`).
- Worktrees created with `-Worktree` live in `<repo>\.claude\worktrees\agent-*`; Claude offers to remove them on exit, or `git worktree prune` after deleting the folder.
- Awake is killed and restarted on every launch; kill it manually with `Stop-Process -Name PowerToys.Awake`.

## Rebuild the exe

```powershell
Install-Module ps2exe -Scope CurrentUser   # once
Invoke-ps2exe .\Start-Agents.ps1 .\Start-Agents.exe -requireAdmin -title 'HumzeenyStation' -description 'Open Claude Code agents in a WT grid' -version 1.0.0
```

ps2exe binaries are antivirus false-positive magnets; if flagged, run the `.ps1` instead — it is the same code.
