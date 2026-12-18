@echo off
rem ValorantAntiCheatToggle.bat - single-file Riot Vanguard on/off toggle (Claude, 2026-07-12)
rem Batch header elevates + hands the PowerShell code below to powershell; batch stops at exit /b.
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((Get-Content -LiteralPath '%~f0' | Select-Object -Skip 12) -join [char]10)"
exit /b

rem ===== PowerShell logic below (executed by the line above, never by cmd) =====
# OFF (default): vgk + vgc disabled -> nothing Riot loads at boot, Valorant won't launch.
# ON  (play mode): vgk = system-start, vgc = manual -> restart, then Valorant works.
$vgk = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk' -ErrorAction SilentlyContinue
if (-not $vgk) {
    Write-Host ''
    Write-Host '  Riot Vanguard (vgk) is not installed on this PC - nothing to toggle.' -ForegroundColor Yellow
    Read-Host '  Press Enter to close'
    exit
}

# Two separate facts: the boot setting (what happens at the next start) and whether the
# vgk driver is loaded right now. Windows cannot unload vgk while the PC runs, so turning
# it OFF only finishes after a restart, and the status shows both.
$bootOn    = $vgk.Start -ne 4
$loadedNow = (Get-Service vgk -ErrorAction SilentlyContinue).Status -eq 'Running'

Write-Host ''
if ($bootOn) {
    Write-Host '  Current state: ON   (Vanguard starts with Windows - Valorant can run)' -ForegroundColor Green
    if (-not $loadedNow) { Write-Host '  Not loaded yet: restart before Valorant will launch.' -ForegroundColor Yellow }
    Write-Host '  Switching it OFF...'
} else {
    Write-Host '  Current state: OFF  (Vanguard does not start with Windows)' -ForegroundColor Yellow
    if ($loadedNow) { Write-Host '  Still running now: restart to finish turning it off.' -ForegroundColor Yellow }
    Write-Host '  Switching it ON...'
}

if (-not $bootOn) {
    # Currently DISABLED -> enable for play
    sc.exe config vgk start= system | Out-Null
    sc.exe config vgc start= demand | Out-Null
    Write-Host ''
    Write-Host '  VANGUARD ON (vgk = system start, vgc = manual)' -ForegroundColor Green
    if ($loadedNow) {
        Write-Host '  The driver is still loaded from this boot, so Valorant may launch without a restart.' -ForegroundColor Gray
        Write-Host '  If Valorant shows a Vanguard error, restart.' -ForegroundColor Gray
    } else {
        Write-Host '  A RESTART is needed before Valorant will launch.' -ForegroundColor Yellow
    }
    Write-Host ''
    $r = Read-Host '  Restart now? (y/n)'
    if ($r -eq 'y') { Restart-Computer -Force }
} else {
    # Currently enabled -> disable again
    # SAFETY: never touch Vanguard while Valorant is running - stopping vgc kicks the player mid-game
    # Exact game process names: a 'VALORANT*' wildcard also matched this tool's own process (ValorantAntiCheatToggle)
    if (Get-Process -Name 'VALORANT', 'VALORANT-Win64-Shipping' -ErrorAction SilentlyContinue) {
        Write-Host ''
        Write-Host '  Valorant is RUNNING - disabling Vanguard now would kick you from the game.' -ForegroundColor Red
        Write-Host '  Close Valorant first, then run this again. Nothing was changed.' -ForegroundColor Yellow
        Read-Host '  Press Enter to close'
        exit
    }
    sc.exe config vgk start= disabled | Out-Null
    sc.exe config vgc start= disabled | Out-Null
    Stop-Service vgc -Force -ErrorAction SilentlyContinue
    # Close the Vanguard tray icon so it does not look like Vanguard is still on
    Stop-Process -Name vgtray -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host '  VANGUARD OFF (vgk + vgc = disabled, tray icon closed)' -ForegroundColor Green
    if ($loadedNow) {
        Write-Host '  The vgk driver is still running until you restart. Windows cannot unload it sooner.' -ForegroundColor Yellow
        Write-Host ''
        $r = Read-Host '  Restart now to finish turning it off? (y/n)'
        if ($r -eq 'y') { Restart-Computer -Force }
    } else {
        Write-Host '  Nothing Riot will load from the next boot onward.' -ForegroundColor Gray
    }
    Write-Host ''
}
Read-Host '  Press Enter to close'
