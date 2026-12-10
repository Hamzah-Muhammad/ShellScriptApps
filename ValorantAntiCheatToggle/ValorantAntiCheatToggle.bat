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
# ON  (play mode): vgk = system-start, vgc = manual -> reboot, then Valorant works.
$vgkStart = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk' -ErrorAction Stop).Start

# Show the starting state before changing anything
Write-Host ''
if ($vgkStart -eq 4) {
    Write-Host '  Current state: OFF  (Vanguard disabled - Valorant will not launch)' -ForegroundColor Yellow
    Write-Host '  Switching it ON...'
} else {
    Write-Host '  Current state: ON   (Vanguard enabled - Valorant can run)' -ForegroundColor Green
    Write-Host '  Switching it OFF...'
}

if ($vgkStart -eq 4) {
    # Currently DISABLED -> enable for play
    sc.exe config vgk start= system | Out-Null
    sc.exe config vgc start= demand | Out-Null
    Write-Host ''
    Write-Host '  VANGUARD ENABLED (vgk=system, vgc=manual)' -ForegroundColor Green
    Write-Host '  A REBOOT is required before Valorant will launch.' -ForegroundColor Yellow
    Write-Host ''
    $r = Read-Host '  Reboot now? (y/n)'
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
    Write-Host ''
    Write-Host '  VANGUARD DISABLED (vgk + vgc = disabled)' -ForegroundColor Green
    Write-Host '  Nothing Riot will load from the next boot onward.' -ForegroundColor Gray
    Write-Host '  (If the vgk driver is currently loaded, it stays inert until reboot - fine.)'
    Write-Host ''
}
Read-Host '  Press Enter to close'
