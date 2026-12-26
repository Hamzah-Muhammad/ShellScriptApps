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
#   OFF: vgk + vgc disabled -> nothing Riot loads at boot, Valorant won't launch.
#   ON:  vgk = system-start, vgc = manual -> restart, then Valorant works.
#   Turning OFF finishes only after a restart: Windows cannot unload the vgk driver while running.
# Needs administrator rights to change the services, so Windows shows the UAC prompt first.

function Get-BootOn { (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk' -ErrorAction SilentlyContinue).Start -ne 4 }

$vgk = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk' -ErrorAction SilentlyContinue
if (-not $vgk) {
    Write-Host ''
    Write-Host '  Riot Vanguard (vgk) is not installed on this PC - nothing to switch.' -ForegroundColor Yellow
    [void](Read-Host '  Press Enter to close')
    exit
}

# Two separate facts: the boot setting (what happens at the next start) and whether the
# vgk driver is loaded right now.
$bootOn    = Get-BootOn
$loadedNow = (Get-Service vgk -ErrorAction SilentlyContinue).Status -eq 'Running'

Write-Host ''
if ($bootOn) {
    Write-Host '  Vanguard is ON   (it starts with Windows, Valorant can run)' -ForegroundColor Green
    if (-not $loadedNow) { Write-Host '  Not loaded yet: restart before Valorant will launch.' -ForegroundColor Yellow }
    $want = 'OFF'
} else {
    Write-Host '  Vanguard is OFF  (it does not start with Windows, Valorant will not launch)' -ForegroundColor Yellow
    if ($loadedNow) { Write-Host '  Still running now: restart to finish turning it off.' -ForegroundColor Yellow }
    $want = 'ON'
}
Write-Host ''

# First prompt. Only "y" or "yes" goes on to the second one. Enter, "n" or anything else leaves it alone.
$answer = "$(Read-Host "  Turn it $want`? Type y for yes, or just press Enter to leave it")".Trim()
if ($answer -notin 'y', 'yes') {
    Write-Host ''
    Write-Host '  Nothing was changed.' -ForegroundColor Gray
    Start-Sleep -Seconds 2
    exit
}

if ($want -eq 'OFF') {
    # SAFETY: never touch Vanguard while Valorant is running - stopping vgc kicks the player mid-game
    # Exact game process names: a 'VALORANT*' wildcard also matched this tool's own process (ValorantAntiCheatToggle)
    if (Get-Process -Name 'VALORANT', 'VALORANT-Win64-Shipping' -ErrorAction SilentlyContinue) {
        Write-Host ''
        Write-Host '  Valorant is RUNNING - turning Vanguard off now would kick you from the game.' -ForegroundColor Red
        Write-Host '  Close Valorant first, then run this again. Nothing was changed.' -ForegroundColor Yellow
        [void](Read-Host '  Press Enter to close')
        exit
    }
}

# Second prompt: a last check before anything changes
Write-Host ''
Write-Host "  You are about to turn Vanguard $want." -ForegroundColor Cyan
$confirm = "$(Read-Host '  Are you sure? Type y to confirm, or press Enter to cancel')".Trim()
if ($confirm -notin 'y', 'yes') {
    Write-Host ''
    Write-Host '  Cancelled. Nothing was changed.' -ForegroundColor Gray
    Start-Sleep -Seconds 2
    exit
}

if ($want -eq 'OFF') {
    sc.exe config vgk start= disabled | Out-Null
    sc.exe config vgc start= disabled | Out-Null
} else {
    sc.exe config vgk start= system | Out-Null
    sc.exe config vgc start= demand | Out-Null
}

# Read the setting back instead of assuming the switch worked
if ((Get-BootOn) -ne ($want -eq 'ON')) {
    Write-Host ''
    Write-Host "  It did NOT switch: Windows refused the change. Vanguard is still $(if ($bootOn) { 'ON' } else { 'OFF' })." -ForegroundColor Red
    [void](Read-Host '  Press Enter to close')
    exit 1
}

Write-Host ''
if ($want -eq 'ON') {
    Write-Host '  Done: Vanguard is now ON.' -ForegroundColor Green
    if ($loadedNow) {
        Write-Host '  The driver is still loaded from this boot, so Valorant may launch without a restart.' -ForegroundColor Gray
        Write-Host '  If Valorant shows a Vanguard error, restart.' -ForegroundColor Gray
    } else {
        Write-Host '  A RESTART is needed before Valorant will launch.' -ForegroundColor Yellow
    }
    $askRestart = $true
} else {
    Stop-Service vgc -Force -ErrorAction SilentlyContinue
    # Close the Vanguard tray icon so it does not look like Vanguard is still on
    Stop-Process -Name vgtray -Force -ErrorAction SilentlyContinue
    Write-Host '  Done: Vanguard is now OFF.' -ForegroundColor Green
    if ($loadedNow) {
        Write-Host '  The driver keeps running until you restart. Windows cannot unload it sooner.' -ForegroundColor Yellow
    } else {
        Write-Host '  Nothing Riot will load from the next boot onward.' -ForegroundColor Gray
    }
    $askRestart = $loadedNow
}
if ($askRestart) {
    Write-Host ''
    if ("$(Read-Host '  Restart the PC now? Type y for yes, or press Enter for later')".Trim() -in 'y', 'yes') { Restart-Computer -Force }
} else {
    Write-Host ''
    [void](Read-Host '  Press Enter to close')
}
