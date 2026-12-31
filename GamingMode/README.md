# GamingMode

One trigger before you play. It closes everything you don't need open, then checks the Windows settings that cost FPS.

## Use

Double-click `GamingMode.exe` (or a shortcut to it with a hotkey such as `Ctrl+Alt+G`). It asks for admin rights, because without them it cannot close apps that run as admin. A small window says what it did and closes itself after 6 seconds.

It runs as admin, so keep the exe in a folder only admins can change, such as `C:\Program Files\GamingMode`. Otherwise another program could swap it for something else that you then approve.

| File | What it is |
|---|---|
| `GamingMode.exe` | Double-click and go |
| `GamingMode.ps1` | The source the exe was built from. Read it here |

## What it does

1. **Asks every open app to close**, the same as clicking its X. An app with unsaved work can still ask you about it; it is then left open and listed.
2. **Stops everything else the game does not need**, windows or not: browsers, Discord (this ends a voice call), Spotify, terminals, updaters, renders. Game launchers and their helpers are stopped too, but only when no game is running. That cancels a download in progress. Call of Duty is recognised from both Steam and Battle.net.
3. **Closes Claude**, with the helpers it started and the desktop app's background service, even when an agent is still working. The chat is saved; `claude --resume` brings it back. Use `-WaitMinutes` or `-KeepClaude` to change that.
4. **Turns the game audio on:** starts Voicemeeter if it is installed but not running. If the ArtIsWar tune is installed, it also checks that both of its devices are on and that Call of Duty is set to use it.
5. **Checks the settings:** fastest power plan, Windows Game Mode on, background game recording off. It fixes these only if they have changed. It also warns when the Windows game scheduler (MMCSS) is not running or the screen runs below 100 Hz.
6. **Tells you what is left:** apps it could not close, and anything still using 5% or more of a processor core. The summary is saved to `C:\Windows\Logs\GamingMode\last_run.txt`, which only admins can change.

## What it never touches

Windows itself, games, anti-cheat, antivirus, drivers, fan, mouse and headset tools, Voicemeeter, VPN, Steam and OBS. Edit `$Keep` (names) and `$KeepPath` (folders) at the top of the script to change this.

## Options

| Option | Effect |
|---|---|
| `-DryRun` | List what would happen, change nothing |
| `-KeepClaude` | Leave Claude open, with its terminal and helpers |
| `-WaitMinutes 10` | Give working agents up to 10 minutes to finish first, then close everything |
| `-Quiet` | No summary window |
| `-Only name1,name2` | Limit closing to these processes (used for testing) |

## Going back

Open your apps again. There is no "off" switch, because nothing is disabled. To undo the settings: choose another plan in Windows power options, and use Settings > Gaming for Game Mode and recording.

## What to expect

Closing apps mostly removes stutters caused by other programs using the processor. If your PC is already idle in the background, average FPS will barely move.

## Building the exe

`Invoke-ps2exe -inputFile GamingMode.ps1 -outputFile GamingMode.exe -noConsole -requireAdmin` with [ps2exe](https://github.com/MScholtes/PS2EXE). Build in a folder without `&` in its path. ps2exe files are a known antivirus false-positive magnet; use the `.ps1` if yours complains.

## Disclaimer

Save your work first. Use at your own risk.