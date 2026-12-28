# GamingMode

One trigger before you play. It closes everything you don't need open, then checks the Windows settings that cost FPS.

## Use

Double-click `GamingMode.exe` (or a shortcut to it with a hotkey such as `Ctrl+Alt+G`). It needs no admin rights. A small window says what it did and closes itself after 6 seconds.

| File | What it is |
|---|---|
| `GamingMode.exe` | Double-click and go |
| `GamingMode.ps1` | The source the exe was built from. Read it here |

## What it does

1. **Asks every open app to close**, the same as clicking its X. An app with unsaved work can still ask you about it; it is then left open and listed.
2. **Stops known background apps** that have no window left: browsers, Discord and other chat apps, Spotify, OneDrive, Docker Desktop. This ends a voice call. Game launchers are stopped too, but only when no game is running. That cancels a download in progress.
3. **Closes the Claude desktop app** and the helpers it started, unless an agent is still working (its session log changed in the last 45 seconds, or it is running a command).
4. **Starts Voicemeeter** if it is installed but not running, because a game that plays through a virtual audio device is silent without it.
5. **Checks the settings:** fastest power plan, Windows Game Mode on, background game recording off. It fixes these only if they have changed. It also warns when the Windows game scheduler (MMCSS) is not running or the screen runs below 100 Hz.

## What it never touches

Games, anti-cheat, antivirus, drivers, fan, mouse and headset tools, Voicemeeter, Steam and OBS. Edit the `$Keep` list at the top of the script to change this.

## Options

| Option | Effect |
|---|---|
| `-DryRun` | List what would happen, change nothing |
| `-KeepClaude` | Leave Claude open |
| `-WaitMinutes 10` | Wait this long for working agents to finish, then close Claude |
| `-Quiet` | No summary window |
| `-Only name1,name2` | Limit closing to these processes (used for testing) |

## Going back

Open your apps again. There is no "off" switch, because nothing is disabled. To undo the settings: choose another plan in Windows power options, and use Settings > Gaming for Game Mode and recording.

## What to expect

Closing apps mostly removes stutters caused by other programs using the processor. If your PC is already idle in the background, average FPS will barely move.

## Building the exe

`Invoke-ps2exe -inputFile GamingMode.ps1 -outputFile GamingMode.exe -noConsole` with [ps2exe](https://github.com/MScholtes/PS2EXE). Build in a folder without `&` in its path. ps2exe files are a known antivirus false-positive magnet; use the `.ps1` if yours complains.

## Disclaimer

Save your work first. Use at your own risk.