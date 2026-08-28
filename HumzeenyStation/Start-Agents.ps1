<#
.SYNOPSIS
    HumzeenyStation - open N Claude Code agents in a 2x2 Windows Terminal grid on the secondary monitor.

.DESCRIPTION
    One command = one named Windows Terminal window ("HumzeenyStation"), maximized on whichever monitor
    Windows Terminal's own initialPosition setting points at (the secondary monitor on this rig), with one
    pane per repo, each already running `claude`. Optional per-agent git worktrees so agents on the same
    repo never step on each other, and PowerToys Awake so the box does not sleep mid-run.

    Re-running with the window already open adds panes into the SAME window (-w name), so you can start
    with 2 agents and add 2 more later.

.PARAMETER Repos
    Repo folder names under -AppsRoot (or absolute paths). Max 4 per grid; extras open as new tabs.
.PARAMETER Worktree
    Give every agent its own git worktree (claude --worktree). Use when two agents share a repo.
.PARAMETER Command
    The command each pane runs. Default: claude. Override for testing, e.g. -Command 'claude --version'.
.PARAMETER AwakeHours
    Keep the PC awake this many hours via PowerToys Awake (if installed). 0 or -NoAwake disables.
.PARAMETER NoElevate
    Do not self-elevate. Default is to relaunch as admin (Claude Code on this rig does PC-level work).
.PARAMETER DryRun
    Print the Windows Terminal command line instead of launching.

.EXAMPLE
    .\Start-Agents.ps1
    # 4 agents: TheEdge, Minni, ClaudeTrader, PrimeInvestingCapital

.EXAMPLE
    .\Start-Agents.ps1 -Repos TheEdge,Minni
    # 2 agents side by side

.EXAMPLE
    .\Start-Agents.ps1 -Repos TheEdge,TheEdge -Worktree
    # 2 isolated worktrees of the same repo

.NOTES
    Compiled to Start-Agents.exe with ps2exe (see README). ASCII-only on purpose: Windows PowerShell 5.1
    mis-parses non-ASCII glyphs in scripts without a BOM.
#>
[CmdletBinding()]
param(
    [string[]]$Repos = @('TheEdge', 'Minni', 'ClaudeTrader', 'PrimeInvestingCapital'),
    [switch]$Worktree,
    [string]$Command = 'claude',
    [int]$AwakeHours = 8,
    [switch]$NoAwake,
    [switch]$NoElevate,
    [switch]$DryRun,
    [string]$AppsRoot = 'C:\Apps',
    [string]$Window = 'HumzeenyStation'
)

$ErrorActionPreference = 'Stop'

# ---------- self-elevate (script or ps2exe exe) ----------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin -and -not $NoElevate -and -not $DryRun) {
    $self = if ($PSCommandPath) { $PSCommandPath } else { [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName }
    $argList = @()
    if ($self -like '*.ps1') { $argList += '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$self`""; $exe = 'powershell.exe' } else { $exe = $self }
    $argList += '-Repos', ($Repos -join ',')
    if ($Worktree) { $argList += '-Worktree' }
    if ($Command -ne 'claude') { $argList += '-Command', "`"$Command`"" }
    $argList += '-AwakeHours', $AwakeHours
    if ($NoAwake) { $argList += '-NoAwake' }
    $argList += '-AppsRoot', "`"$AppsRoot`"", '-Window', $Window
    Start-Process $exe -ArgumentList ($argList -join ' ') -Verb RunAs
    exit
}

# ---------- resolve repos ----------
$targets = foreach ($r in $Repos) {
    $p = if ([IO.Path]::IsPathRooted($r)) { $r } else { Join-Path $AppsRoot $r }
    if (-not (Test-Path $p -PathType Container)) { throw "Repo folder not found: $p" }
    [pscustomobject]@{ Path = (Resolve-Path $p).Path; Name = Split-Path $p -Leaf }
}
if (-not $targets) { throw 'No repos given.' }

# duplicate names get a suffix so pane titles / worktree names stay unique
$seen = @{}
$targets = foreach ($t in $targets) {
    $n = $t.Name; if ($seen.ContainsKey($n)) { $seen[$n]++; $n = "$n-$($seen[$n])" } else { $seen[$n] = 1 }
    [pscustomobject]@{ Path = $t.Path; Title = $n }
}

# ---------- build the Windows Terminal command line ----------
function Q([string]$s) { if ($s -match '[\s"]') { '"' + ($s -replace '"', '\"') + '"' } else { $s } }

function PaneCommand([string]$title) {
    $c = $Command
    if ($Command -eq 'claude') {
        $c = "claude --name $(Q $title)"
        if ($Worktree) { $c += " --worktree $(Q ("agent-" + $title.ToLower()))" }
    }
    # pwsh keeps the pane alive after claude exits so you can read the last output
    return "pwsh -NoExit -Command $c"
}

$wt = @('-w', $Window, '-M')
$i = 0
foreach ($t in $targets) {
    $i++
    $tail = @('-d', (Q $t.Path), '--title', (Q $t.Title), (PaneCommand $t.Title))
    switch ($i) {
        1 { $wt += @('new-tab') + $tail }
        2 { $wt += @(';', 'split-pane', '-V') + $tail }
        3 { $wt += @(';', 'move-focus', 'left', ';', 'split-pane', '-H') + $tail }
        4 { $wt += @(';', 'move-focus', 'right', ';', 'split-pane', '-H') + $tail }
        default { $wt += @(';', 'new-tab') + $tail }
    }
}
$cmdline = $wt -join ' '

if ($DryRun) {
    "wt.exe $cmdline"
    exit 0
}

# ---------- launch ----------
Start-Process 'wt.exe' -ArgumentList $cmdline
Write-Host "HumzeenyStation: $($targets.Count) agent pane(s) -> window '$Window'"
$targets | ForEach-Object { Write-Host ("  {0,-28} {1}" -f $_.Title, $_.Path) }

# ---------- keep awake (PowerToys Awake, optional) ----------
if (-not $NoAwake -and $AwakeHours -gt 0) {
    $awake = @('C:\Program Files\PowerToys\PowerToys.Awake.exe', 'C:\Program Files\PowerToys\WinUI3Apps\PowerToys.Awake.exe',
               "$env:LOCALAPPDATA\PowerToys\PowerToys.Awake.exe", "$env:LOCALAPPDATA\PowerToys\WinUI3Apps\PowerToys.Awake.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($awake) {
        Get-Process PowerToys.Awake -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Process $awake -ArgumentList "--time-limit $($AwakeHours * 3600) --display-on false"
        Write-Host "Awake: PC will not sleep for $AwakeHours h (display may still turn off)."
    } else {
        Write-Host 'Awake: PowerToys not found - PC may sleep per the power plan. Install PowerToys or pass -NoAwake to silence this.'
    }
}
