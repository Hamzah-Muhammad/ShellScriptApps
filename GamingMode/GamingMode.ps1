# GamingMode: one trigger before you play. Closes everything the game does not need (Claude and Discord too), turns the
# game audio on, then checks the Windows settings that cost FPS.
# Never touches: Windows itself, games, launchers of a running game, anti-cheat, antivirus, drivers, fan/mouse/headset tools, Steam.
[CmdletBinding()]  # an unknown option stops the script instead of being ignored
param(
    [switch]$DryRun,        # list what would happen, change nothing
    [switch]$KeepClaude,    # leave Claude open, with its terminal and helpers
    [switch]$Quiet,         # no summary window
    [int]$WaitMinutes = 0,  # give working agents up to this long to finish first; then everything closes anyway
    [string]$AgentApp = 'claude',
    [string]$AgentLogs = "$env:USERPROFILE\.claude\projects",
    [string[]]$Only         # limit closing to these process names (used by the tests)
)
$ErrorActionPreference = 'SilentlyContinue'

# Left open even though they have a window.
$Keep = 'explorer','steam','steamwebhelper','obs64','FanControl','MSIAfterburner','RTSS','lghub','lghub_agent',
        'NVIDIA App','NVIDIA Overlay','nvcontainer','nvcplui','ProtonVPN','ApplicationFrameHost','TextInputHost','GamingMode','voicemeeter','voicemeeter_x64'
# Also left running when they have no window: security, anti-cheat, drivers, fans, headset, network and audio tools.
$KeepPath = '\\Windows Defender|\\Riot Vanguard\\|EasyAntiCheat|BattlEye|\\FACEIT|\\NVIDIA Corporation\\|\\AMD\\|\\Realtek\\|\\LGHUB\\|\\Logi|' +
            '\\Steam\\|\\FanControl\\|\\MSI Afterburner\\|\\RivaTuner|\\VB\\|\\EqualizerAPO\\|\\Proton|\\NETGEAR\\|GameInput|GamingServices|\\obs-studio\\|\\microsoft shared\\ink\\'
# Holds no unsaved work, so it is stopped even when it asks "close all tabs?".
$Force = 'WindowsTerminal'
# Audio mixer that game sound can depend on. Started when it is installed but not running.
$Mixer = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'VB\Voicemeeter\voicemeeter_x64.exe'
# Apps that hide in the background instead of quitting. Safe to stop once they have no window.
$Background = 'chrome','msedge','firefox','brave','Discord','Spotify','Slack','Teams','ms-teams','Zoom','OneDrive','Docker Desktop','PhoneExperienceHost'
# Only when no game is running, because a running game can depend on them.
$Launchers = 'EpicGamesLauncher','EpicWebHelper','EADesktop','EALauncher','Battle.net','GalaxyClient','CurseForge','UbisoftConnect','upc',
             'RiotClientServices','RiotClientUx','RiotClientUxRender','RiotClientCrashHandler','Riot Client'
$GamePath = '\\steamapps\\common\\|\\Epic Games\\(?!Launcher)|\\Riot Games\\(?!Riot Client)|\\EA Games\\|\\XboxGames\\|\\Rockstar Games\\|\\\.minecraft\\|\\Minecraft|\\Call of Duty\\'
# Anti-cheat can hide a running game's folder, so these games are also known by name.
$GameName = 'cod'
# Battle.net's helpers. Like the launchers, left alone while a game is running.
$LauncherPath = '\\Battle\.net\\'

$log = New-Object System.Collections.Generic.List[string]
$session = (Get-Process -Id $PID).SessionId
$before = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory

# Working agents first, because closing the terminal would close them too.
$busyCheck = {
    $ids = @(Get-Process $AgentApp).Id
    [bool](Get-ChildItem $AgentLogs -Recurse -Filter *.jsonl | Where-Object { $_.LastWriteTime -gt (Get-Date).AddSeconds(-45) } | Select-Object -First 1) -or
    [bool](Get-CimInstance Win32_Process -Filter "Name='bash.exe' or Name='pwsh.exe' or Name='powershell.exe' or Name='ffmpeg.exe'" |
           Where-Object { $_.ProcessId -ne $PID -and ($_.Name -eq 'ffmpeg.exe' -or $ids -contains $_.ParentProcessId) })
}
$claudeInScope = -not $KeepClaude -and (-not $Only -or $Only -contains $AgentApp) -and (Get-Process $AgentApp | Where-Object { $_.SessionId -eq $session })
if ($claudeInScope) {
    $giveUp = (Get-Date).AddMinutes($WaitMinutes)
    while (($busy = & $busyCheck) -and -not $DryRun -and (Get-Date) -lt $giveUp) { Start-Sleep -Seconds 3 }
}
# Claude, everything it started, and (for -KeepClaude) the terminal it runs in.
$all = Get-CimInstance Win32_Process
$tree = New-Object System.Collections.Generic.HashSet[int]
foreach ($i in @(Get-Process $AgentApp | Where-Object { $_.SessionId -eq $session }).Id) { if ($i) { [void]$tree.Add($i) } }
if ($KeepClaude) {
    do { $n = $tree.Count; foreach ($x in $all) { if ($tree.Contains([int]$x.ProcessId)) { $up = $all | Where-Object { $_.ProcessId -eq $x.ParentProcessId -and $_.Name -match '^(cmd|pwsh|powershell|bash|WindowsTerminal)\.exe$' }; if ($up) { [void]$tree.Add([int]$up.ProcessId) } } } } while ($tree.Count -gt $n)
}
do { $n = $tree.Count; foreach ($x in $all) { if ($tree.Contains([int]$x.ParentProcessId)) { [void]$tree.Add([int]$x.ProcessId) } } } while ($tree.Count -gt $n)

$mine = Get-Process | Where-Object { $_.SessionId -eq $session -and $_.Id -ne $PID -and $_.Path }
$game = @($mine | Where-Object { $_.Path -match $GamePath }) + @(Get-Process -Name $GameName | Where-Object { $_.SessionId -eq $session }) | Select-Object -First 1
$skip = { param($p) $p.Path -like "$env:windir\*" -or $p.Path -match $GamePath -or $GameName -contains $p.Name -or ($game -and $p.Path -match $LauncherPath) -or $Keep -contains $p.Name -or $Launchers -contains $p.Name -or
          $p.Name -eq $AgentApp -or ($KeepClaude -and $tree.Contains($p.Id)) -or ($Only -and $Only -notcontains $p.Name) }

# 1. Ask every open app to close, the same as clicking its X, so it can still ask about unsaved work.
$windows = @($mine | Where-Object { $_.MainWindowHandle -ne 0 -and -not (& $skip $_) })
if ($DryRun) { $windows | ForEach-Object { $log.Add("Would close: $($_.Name)") } }
else {
    $asked = @{}  # each window is asked once; an app with several windows shows the next one after the first closes
    $end = (Get-Date).AddSeconds(8)
    do {
        $open = @($windows | ForEach-Object { Get-Process -Id $_.Id } | Where-Object { $_ })
        foreach ($p in $open) {
            $h = "$($p.MainWindowHandle)"
            if ($h -ne '0' -and -not $asked[$h]) { $asked[$h] = $true; [void]$p.CloseMainWindow() }
        }
        Start-Sleep -Milliseconds 300
    } while ($open -and (Get-Date) -lt $end)
    foreach ($p in $windows) {
        $now = Get-Process -Id $p.Id
        if (-not $now) { $log.Add("Closed: $($p.Name)") }
        elseif ($Force -contains $p.Name) { $now | Stop-Process -Force; $log.Add("Closed: $($p.Name)") }
        elseif ($now.MainWindowHandle -ne 0) { $log.Add("STILL OPEN, it may be asking you something: $($p.Name)") }
    }
}

# 2. Stop known apps that keep running with no window.
$stop = $Background | Where-Object { $Keep -notcontains $_ }
if ($game) { $log.Add("Game running ($($game.Name)): game launchers left alone") } else { $stop += $Launchers }
foreach ($n in $stop) {
    if ($Only -and $Only -notcontains $n) { continue }
    $left = @(Get-Process -Name $n | Where-Object { $_.SessionId -eq $session })
    if (-not $left) { continue }
    if ($DryRun) { if ($windows.Name -notcontains $n) { $log.Add("Would stop in the background: $n") }; continue }
    if ($left | Where-Object { $_.MainWindowHandle -ne 0 }) { if ($Launchers -notcontains $n) { continue } }
    $left | Stop-Process -Force
    Start-Sleep -Milliseconds 300
    if ((Get-Process -Name $n | Where-Object { $_.SessionId -eq $session })) { $log.Add("STILL OPEN: $n") }
    elseif (-not $log.Contains("Closed: $n")) { $log.Add("Closed: $n") }
}

# 3. Claude, with the helpers it started (tool servers, shells, dev servers), because those can outlive it.
if ($claudeInScope) {
    if ($DryRun) { $log.Add('Would close: Claude and the helpers it started') }
    else {
        $helpers = $all | Where-Object { $tree.Contains([int]$_.ProcessId) -and $_.ProcessId -ne $PID -and $_.Name -match '^(node|cmd|bash|sh|pwsh|powershell|python|pythonw|uv|uvx|bun|deno|ffmpeg)\.exe$' }
        Get-Process $AgentApp | Where-Object { $_.SessionId -eq $session } | Stop-Process -Force
        Start-Sleep -Milliseconds 1500
        $helpers | ForEach-Object { $h = $_; Get-Process -Id $h.ProcessId | Where-Object { "$($_.Name).exe" -eq $h.Name } } | Stop-Process -Force
        if (Get-Process $AgentApp | Where-Object { $_.SessionId -eq $session }) { $log.Add('STILL OPEN: Claude. Close its window yourself.') }
        else { $log.Add('Closed: Claude' + $(if ($busy) { '. It was active in the last minute; its chat is saved, "claude --resume" brings it back.' })) }
    }
}
if (-not $KeepClaude -and -not $Only -and (Get-Service CoworkVMService).Status -eq 'Running') {
    # The Claude desktop app's own service. The app starts it again when it opens.
    if ($DryRun) { $log.Add("Would stop: Claude's background service") }
    else { Stop-Service CoworkVMService -Force; $log.Add($(if ((Get-Service CoworkVMService).Status -eq 'Running') { "STILL RUNNING: Claude's background service" } else { "Stopped: Claude's background service" })) }
}
# 4. Everything else that runs without a window and is not needed.
$shown = @(Get-Process | Where-Object { $_.SessionId -eq $session -and $_.MainWindowHandle -ne 0 }).Name
$rest = @(Get-Process | Where-Object { $_.SessionId -eq $session -and $_.Id -ne $PID -and $_.Path -and $shown -notcontains $_.Name -and $_.Path -notmatch $KeepPath -and
                                       -not ($DryRun -and ($stop -contains $_.Name -or $tree.Contains($_.Id))) -and -not (& $skip $_) })
if ($rest) {
    $names = ($rest.Name | Sort-Object -Unique) -join ', '
    if ($DryRun) { $log.Add("Would stop in the background: $names") }
    else {
        $rest | Stop-Process -Force
        $log.Add("Closed in the background: $names")
    }
}
# 5. Game audio. Without its mixer, a game that plays through a virtual audio device is silent.
if (-not $Only -and (Test-Path $Mixer) -and -not (Get-Process voicemeeter, voicemeeter_x64)) {
    if ($DryRun) { $log.Add('Would start: Voicemeeter') }
    else {
        # Through the desktop, so the mixer does not inherit this script's admin rights.
        try { $h = 0; (New-Object -ComObject Shell.Application).Windows().FindWindowSW(0, $null, 8, [ref]$h, 1).Document.Application.ShellExecute($Mixer, '', '', 'open', 7) }
        catch { Start-Process $Mixer -WindowStyle Minimized }
        for ($i = 0; $i -lt 16 -and -not (Get-Process voicemeeter, voicemeeter_x64); $i++) { Start-Sleep -Milliseconds 500 }
        $log.Add($(if (Get-Process voicemeeter, voicemeeter_x64) { 'Started: Voicemeeter' } else { 'CHECK: Voicemeeter did not start. Game sound through it will be silent.' }))
    }
}
# ArtIsWar tune (only when it is installed): both of its devices on, mixer running, and Call of Duty still pointed at it.
if (-not $Only) {
    $dev = { param($kind, $name) Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\$kind" | Where-Object { (Get-ItemProperty "$($_.PSPath)\Properties").'{a45c254e-df1c-4efd-8020-67d146a850e0},2' -eq $name } | Select-Object -First 1 }
    $tune = & $dev 'Render' 'Art Tune +'
    if ($tune) {
        $bad = @()
        if ((Get-ItemProperty $tune.PSPath).DeviceState -ne 1) { $bad += 'the "Art Tune +" device is off' }
        if ((Get-ItemProperty (& $dev 'Capture' 'Art Tune Unified Output').PSPath).DeviceState -ne 1) { $bad += 'the "Art Tune Unified Output" device is off' }
        if (-not (Get-Process voicemeeter, voicemeeter_x64) -and -not $DryRun) { $bad += 'Voicemeeter is not running' }
        $cod = Get-ChildItem "$env:LOCALAPPDATA\Activision\Call of Duty\players\s.*.cod*.txt" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($cod) { $line = Select-String -Path $cod.FullName -Pattern '^SoundOutputDevice@' | Select-Object -First 1; if ($line -and $line.Line -notlike "*$($tune.PSChildName)*") { $bad += 'Call of Duty is set to another device; pick "Art Tune +" as Game Sound Device in its audio settings' } }
        $log.Add($(if ($bad) { "CHECK Art of War audio: $($bad -join '; ')" } else { 'Art of War audio: ON' }))
    }
}
# 6. Settings that cost FPS when something has changed them back.
if (-not $Only) {
    $plans = powercfg.exe /list
    $best = @($plans | Where-Object { $_ -match 'Ultimate Performance' }) + @($plans | Where-Object { $_ -match 'High performance' }) | Select-Object -First 1
    if ($best -match '([0-9a-f-]{36})' -and $best -notmatch '\*\s*$') {
        $guid = $Matches[1]
        if ($DryRun) { $log.Add('Would switch to the fastest power plan') } else { powercfg.exe /setactive $guid; $log.Add('Power plan switched to the fastest one') }
    }
    foreach ($v in @(@('HKCU:\Software\Microsoft\GameBar','AutoGameModeEnabled',1,'Windows Game Mode on'), @('HKCU:\System\GameConfigStore','GameDVR_Enabled',0,'Background game recording off'))) {
        if ((Get-ItemProperty $v[0]).($v[1]) -ne $v[2]) {
            if ($DryRun) { $log.Add("Would set: $($v[3])") }
            else { if (-not (Test-Path $v[0])) { New-Item $v[0] -Force | Out-Null }; Set-ItemProperty $v[0] $v[1] $v[2] -Type DWord; $log.Add("Set: $($v[3])") }
        }
    }
    if ((Get-Service MMCSS).Status -ne 'Running') { $log.Add('CHECK: the Windows game scheduler (MMCSS) is not running. This costs FPS.') }
    foreach ($g in Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentRefreshRate -and $_.CurrentRefreshRate -lt 100 -and $_.MaxRefreshRate -gt $_.CurrentRefreshRate }) {
        $log.Add("CHECK: your screen is running at only $($g.CurrentRefreshRate) Hz")
    }
}

# 7. Say what is left: windows this script may not close (only when it was started without admin rights), and anything still busy.
if (-not $Only) {
    $admin = Get-Process | Where-Object { $_.SessionId -eq $session -and -not $_.Path -and $_.MainWindowHandle -ne 0 -and $Keep -notcontains $_.Name -and $GameName -notcontains $_.Name } | Select-Object -ExpandProperty Name -Unique
    if ($admin) { $log.Add("STILL OPEN, runs as admin, close it yourself: $($admin -join ', ')") }
    $a = @{}; Get-CimInstance Win32_PerfRawData_PerfProc_Process | ForEach-Object { $a["$($_.IDProcess)"] = $_ }
    Start-Sleep -Seconds 3
    $busyNow = Get-CimInstance Win32_PerfRawData_PerfProc_Process | Where-Object { $_.IDProcess -ne 0 -and $_.IDProcess -ne $PID -and $a["$($_.IDProcess)"] -and $_.Name -notmatch '^(_Total|Idle|System|dwm|WmiPrvSE)' } | ForEach-Object {
        $o = $a["$($_.IDProcess)"]
        [pscustomobject]@{ Id = $_.IDProcess; Name = $_.Name -replace '#\d+$'; Pct = 100 * ($_.PercentProcessorTime - $o.PercentProcessorTime) / ($_.Timestamp_Sys100NS - $o.Timestamp_Sys100NS) }
    } | Where-Object { -not $game -or $_.Name -ne $game.Name } | Group-Object Name | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Pct = ($_.Group | Measure-Object Pct -Sum).Sum } } |
        Where-Object { $_.Pct -ge 5 } | Sort-Object Pct -Descending | Select-Object -First 5
    if ($busyNow) { $log.Add('Still using the processor (% of one core): ' + (($busyNow | ForEach-Object { "$($_.Name) $([math]::Round($_.Pct))" }) -join ', ')) }
    else { $log.Add('Nothing in the background is using the processor.') }
}

$after = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
if (-not $DryRun) { $log.Add(('Memory freed: {0:n1} GB ({1:n1} GB free)' -f [math]::Max(0, ($after - $before) / 1MB), ($after / 1MB))) }
$text = $log -join "`r`n"
# Only admins can write here. An admin script must not write to a folder other programs can redirect.
$file = Join-Path ([Environment]::GetFolderPath('Windows')) 'Logs\GamingMode\last_run.txt'
if (-not $DryRun -and -not $Only) {
    # Admins and Windows may change it, everyone else (this account without admin rights included) may only read it.
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetSecurityDescriptorSddlForm('O:BAG:BAD:P(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)(A;OICI;0x1200a9;;;BU)(A;OICI;0x1200a9;;;OW)')
    [void][IO.Directory]::CreateDirectory((Split-Path $file), $acl)
    Set-Content $file ("$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`r`n$text")
}
if ($Quiet -or $DryRun) { $text } else { [void](New-Object -ComObject WScript.Shell).Popup($text, 6, 'Gaming Mode is on', 64) }