# ValorantAntiCheatToggle

Shows whether **Riot Vanguard** (Valorant's kernel-level anticheat) is on or off, then asks if you want to switch it — so no Riot software runs at Windows startup unless you're actually about to play.

Vanguard's `vgk.sys` driver loads at **boot** and runs with kernel privileges whether or not you're playing. If you only play Valorant occasionally, this keeps your boots clean and flips Vanguard back on when you want to play.

## Use

Grab either file — they do the identical thing:

| File | What it is |
|---|---|
| `ValorantAntiCheatToggle.exe` | Double-click and go (UAC prompt appears — it needs admin to change service config) |
| `ValorantAntiCheatToggle.bat` | Same logic as a readable script, for people who (rightly) don't run random exes |
| `ValorantAntiCheatToggle.ps1` | The PowerShell source the exe was compiled from — audit it here |

Opening it changes nothing. It shows the current state and asks; type `y` to switch, then `y` again to confirm. Pressing Enter at either question leaves it as it is.

- **Vanguard currently OFF, you confirm** → enables it (`vgk` = system-start, `vgc` = manual) and offers to reboot. After the reboot, Valorant launches normally.
- **Vanguard currently ON, you confirm** → disables both services, closes the Vanguard tray icon and, if the `vgk` driver is still loaded, offers to restart. From the next boot onward, zero Riot code loads.

**Safety guard (v1.1):** if Valorant is running, the toggle refuses to disable Vanguard — stopping the `vgc` service mid-game kicks you out of your match (learned the hard way). Close the game first. v1.2 fixed this check falsely saying Valorant was running every time: a `VALORANT*` wildcard matched the toggle's own process, so it now checks the exact game process names (`VALORANT`, `VALORANT-Win64-Shipping`).

**Starting state (v1.2):** the window shows the current state (ON or OFF) before it switches.

**Boot setting vs. running now (v1.3):** ON/OFF is what happens at the next boot. Windows cannot unload the `vgk` driver while the PC is on, so after switching OFF it keeps running until you restart. The window now says so ("Still running now: restart to finish turning it off") and offers the restart, where v1.2 showed OFF while Vanguard was still active and called the loaded driver "inert".

**Asks first (v1.4):** earlier versions switched as soon as you opened them. Now nothing changes until you type `y`, and (v1.5) `y` a second time to confirm. After a switch the tool reads the setting back and tells you if Windows refused it.

## Why a restart is needed

Riot requires the `vgk` kernel driver to be loaded **from boot** — it cannot be started on demand. Enabling without rebooting leaves Valorant showing a Vanguard error (VAN9001-style) until you restart. The same works the other way: switching OFF only takes effect after a restart.

## Manual equivalent (no tool needed)

Run from an elevated prompt:

```
:: enable (then reboot):
sc config vgk start= system && sc config vgc start= demand

:: disable:
sc config vgk start= disabled && sc config vgc start= disabled
```

## Antivirus note on the exe

The exe was produced from `ValorantAntiCheatToggle.ps1` with [ps2exe](https://github.com/MScholtes/PS2EXE). PS2EXE-wrapped binaries are a well-known **antivirus false-positive magnet** — if your AV flags it, that's why. Use the `.bat` or `.ps1` instead if you prefer; they're plain text and do exactly the same thing.

## How the .bat holds PowerShell

The batch header (lines 1–10) self-elevates, then pipes its own file contents from line 13 down into `powershell` via `Invoke-Expression`; `exit /b` stops cmd from reading further. If you edit the header's line count, update the `-Skip 12` to match.

## Disclaimer

This only changes the Windows start type of Riot's own services (`vgk`, `vgc`) — it doesn't modify, patch, or interfere with Vanguard itself, and disabling it is the same thing Riot's own support articles describe. Use at your own risk; not affiliated with Riot Games.
