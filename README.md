# ShellScriptApps

A collection of small, self-contained Windows tools ("mini apps") — each solves one specific goal and lives in its own folder with its own README, a readable script, and a double-clickable `.exe`.

Rules every project here follows:

- **One folder = one tool**, documented by its own `README.md` (what it does, how it runs, side effects, how to revert).
- **Always auditable** — the `.ps1`/`.bat` source ships alongside any compiled `.exe`, so you can read exactly what runs before trusting it.
- **Exe convenience** — exes are compiled from the included PowerShell source with [ps2exe](https://github.com/MScholtes/PS2EXE). ps2exe binaries are known antivirus false-positive magnets; if flagged, use the script version instead.

## Projects

| Project | What it does |
|---|---|
| [ValorantAntiCheatToggle](ValorantAntiCheatToggle/) | One double-click toggles Riot Vanguard (Valorant's kernel anticheat) on/off, so it never runs at startup unless you're actually playing |
| [HumzeenyStation](HumzeenyStation/) | One double-click opens a 2x2 grid of Claude Code agents (one per repo, optional git worktrees) in a named Windows Terminal window on the secondary monitor, and keeps the PC awake for the run |

*Python equivalents live in the [PythonApps](https://github.com/Hamzah-Muhammad/PythonApps) repo.*
