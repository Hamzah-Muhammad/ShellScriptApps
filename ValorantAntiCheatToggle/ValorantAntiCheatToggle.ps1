# ValorantAntiCheatToggle.ps1 - source for ValorantAntiCheatToggle.exe (compiled with ps2exe, -requireAdmin)
# Toggles Riot Vanguard (Valorant's kernel anticheat) between:
#   OFF (default): vgk + vgc disabled -> nothing Riot loads at boot, Valorant won't launch.
#   ON  (play mode): vgk = system-start, vgc = manual -> reboot, then Valorant works.
# The exe embeds a requireAdministrator manifest, so Windows shows the UAC prompt automatically.

$vgk = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk' -ErrorAction SilentlyContinue
if (-not $vgk) {
    Write-Host ''
    Write-Host '  Riot Vanguard (vgk) is not installed on this PC - nothing to toggle.' -ForegroundColor Yellow
    Read-Host '  Press Enter to close'
    exit
}

# Show the starting state before changing anything
Write-Host ''
if ($vgk.Start -eq 4) {
    Write-Host '  Current state: OFF  (Vanguard disabled - Valorant will not launch)' -ForegroundColor Yellow
    Write-Host '  Switching it ON...'
} else {
    Write-Host '  Current state: ON   (Vanguard enabled - Valorant can run)' -ForegroundColor Green
    Write-Host '  Switching it OFF...'
}

if ($vgk.Start -eq 4) {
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
