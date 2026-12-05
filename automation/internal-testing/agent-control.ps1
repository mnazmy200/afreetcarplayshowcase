# AFREET PC agent: lifecycle control (Windows, current user, no administrator rights).
#
#   agent-control.ps1 install     one time: scheduled task "Afreet PC agent" (starts at log-on, in your desktop
#                                 session so Chrome can open), the afreet-agent: link used by the Admin Panel
#                                 buttons, and removal of the older Startup shortcut. Then starts the agent.
#   agent-control.ps1 uninstall   stops the agent and removes the task, the link and the shortcut.
#                                 Pairing (agent-token.dpapi), config.json, the Chrome profile and logs are kept.
#   agent-control.ps1 start | stop | restart | status
#   agent-control.ps1 supervise   what the scheduled task runs: keeps exactly one agent alive, restarts it after an
#                                 unexpected exit (5 s, doubling up to 5 min), writes logs. Do not run by hand.
#   agent-control.ps1 -Url afreet-agent:start|stop|restart     what the link runs (nothing else is accepted)
#
# Files: %USERPROFILE%\.afreet-agent\logs\agent-YYYYMMDD.log (agent output) and control-YYYYMMDD.log (this
# script), kept 14 days; status.json; stop.flag.
# The agent itself redacts its log lines and never logs cookies, tokens or the session; this script only adds
# its own start/stop/exit lines.
param([Parameter(Position = 0)][string]$Action = 'status', [string]$Url)
$ErrorActionPreference = 'Stop'

$Dir      = $PSScriptRoot
$Self     = Join-Path $Dir 'agent-control.ps1'
$Home2    = Join-Path $env:USERPROFILE '.afreet-agent'
$LogDir   = Join-Path $Home2 'logs'
$StopFlag = Join-Path $Home2 'stop.flag'
$StatusF  = Join-Path $Home2 'status.json'
$TaskName = 'Afreet PC agent'
$ProtoKey = 'HKCU:\Software\Classes\afreet-agent'
$OldLnk   = Join-Path ([Environment]::GetFolderPath('Startup')) 'Afreet PC agent.lnk'
$PsArgs   = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Self`""

function Write-Log([string]$name, [hashtable]$f = @{}) {
  New-Item -ItemType Directory -Force $LogDir | Out-Null
  $o = [ordered]@{ t = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ'); event = $name }
  foreach ($k in $f.Keys) { $o[$k] = $f[$k] }
  # own file: the agent's log is held open by its output redirect while it runs
  try { Add-Content -Path (Join-Path $LogDir ("control-{0:yyyyMMdd}.log" -f (Get-Date))) -Value ($o | ConvertTo-Json -Compress) -Encoding utf8 } catch { }
}
function Set-Status([hashtable]$s) {
  $s.updated_at = (Get-Date).ToUniversalTime().ToString('o')
  ($s | ConvertTo-Json -Compress) | Set-Content -Path $StatusF -Encoding utf8
}
function Get-AgentProcs {
  @(Get-CimInstance Win32_Process -Filter "Name='node.exe'" | Where-Object { $_.CommandLine -match 'agent\.ts"?\s+run' })
}
function Get-Task { Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue }
function Find-Node {
  $c = Get-Command node.exe -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  $p = Join-Path $env:ProgramFiles 'nodejs\node.exe'
  if (Test-Path $p) { return $p }
  throw 'node.exe not found'
}
function Wait-Tick([int]$seconds) {   # sleeps, but wakes up early when Stop was pressed
  for ($i = 0; $i -lt $seconds; $i++) { if (Test-Path $StopFlag) { return }; Start-Sleep 1 }
}

# ------------------------------------------------------------------ supervisor (run by the scheduled task)
function Invoke-Supervise {
  $mutex = New-Object System.Threading.Mutex($false, 'Local\AfreetPcAgentSupervisor')
  if (-not $mutex.WaitOne(0)) { return }            # another supervisor already runs: never two
  try {
    New-Item -ItemType Directory -Force $LogDir | Out-Null
    Get-ChildItem $LogDir -Filter '*.log' | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-14) } | Remove-Item -Force
    Write-Log 'supervisor_started' @{ pid = $PID }
    $backoff = 5; $adopted = $null
    while (-not (Test-Path $StopFlag)) {
      if (-not (Test-Path (Join-Path $Home2 'agent-token.dpapi'))) {
        Set-Status @{ state = 'error'; last_error = 'not paired'; supervisor_pid = $PID }
        Write-Log 'not_paired' @{ hint = 'Admin Panel > Pair PC, then npm run agent:pair -- CODE' }
        Wait-Tick 300; continue
      }
      # an agent started some other way (e.g. a terminal): leave it alone and take over when it exits
      $other = @(Get-AgentProcs)   # @(): PowerShell 5.1 unrolls a single result and .Count is then empty
      if ($other.Count) {
        if ($adopted -ne $other[0].ProcessId) {
          $adopted = $other[0].ProcessId
          Write-Log 'waiting_for_existing_agent' @{ agent_pid = $adopted }
          Set-Status @{ state = 'running'; mode = 'external'; agent_pid = $adopted; supervisor_pid = $PID }
        }
        Wait-Tick 5; continue
      }
      $adopted = $null

      $log = Join-Path $LogDir ("agent-{0:yyyyMMdd}.log" -f (Get-Date))
      $psi = New-Object System.Diagnostics.ProcessStartInfo
      $psi.FileName = $env:ComSpec
      $psi.Arguments = "/d /s /c `"`"$(Find-Node)`" src\agent.ts run >> `"$log`" 2>&1`""
      $psi.WorkingDirectory = $Dir
      $psi.UseShellExecute = $false
      $psi.CreateNoWindow = $true
      $started = Get-Date
      $p = [System.Diagnostics.Process]::Start($psi)
      Start-Sleep 2
      $node = @(Get-AgentProcs)[0]
      Write-Log 'agent_launched' @{ agent_pid = $node.ProcessId; supervisor_pid = $PID }
      Set-Status @{ state = 'running'; mode = 'supervised'; agent_pid = $node.ProcessId; supervisor_pid = $PID; started_at = $started.ToUniversalTime().ToString('o') }
      $p.WaitForExit()
      $code = $p.ExitCode
      if (Test-Path $StopFlag) { Write-Log 'agent_stopped_by_request' @{ exit_code = $code }; break }

      $lastLine = (Get-Content $log -Tail 30 -ErrorAction SilentlyContinue | Where-Object { $_ -match '"event":"agent_stopped"' } | Select-Object -Last 1)
      if (((Get-Date) - $started).TotalMinutes -ge 10) { $backoff = 5 }
      Write-Log 'agent_exited_unexpectedly' @{ exit_code = $code; restart_in_s = $backoff }
      Set-Status @{ state = 'error'; last_exit_code = $code; last_error = "$lastLine"; restarting_in_s = $backoff; supervisor_pid = $PID; last_exit_at = (Get-Date).ToUniversalTime().ToString('o') }
      Wait-Tick $backoff
      $backoff = [Math]::Min($backoff * 2, 300)
    }
    Set-Status @{ state = 'stopped'; supervisor_pid = $null }
    Write-Log 'supervisor_stopped' @{ pid = $PID }
  } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}

# ------------------------------------------------------------------ lifecycle commands
function Invoke-Start {
  if (-not (Get-Task)) { throw "Not installed: run  powershell -ExecutionPolicy Bypass -File `"$Self`" install" }
  Remove-Item $StopFlag -Force -ErrorAction SilentlyContinue
  if ((Get-Task).State -ne 'Running') { Start-ScheduledTask -TaskName $TaskName }   # the task also ignores a 2nd instance
  Write-Log 'start_requested'
  'Start requested (the Admin Panel shows Running within about 15 seconds).'
}
function Invoke-Stop {
  New-Item -ItemType Directory -Force $Home2 | Out-Null
  Set-Content $StopFlag 'stop' -Encoding ascii
  Write-Log 'stop_requested'
  Get-AgentProcs | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  for ($i = 0; $i -lt 20 -and (Get-Task) -and (Get-Task).State -eq 'Running'; $i++) { Start-Sleep 1 }
  if ((Get-Task) -and (Get-Task).State -eq 'Running') { Stop-ScheduledTask -TaskName $TaskName }
  Set-Status @{ state = 'stopped'; supervisor_pid = $null }
  'Stopped. It starts again at the next log-on, or with Start.'
}
function Get-AgentStatus {
  $t = Get-Task
  [ordered]@{
    installed   = [bool]$t
    task_state  = if ($t) { "$($t.State)" } else { $null }
    agent_pids  = @(Get-AgentProcs | ForEach-Object { $_.ProcessId })
    stop_flag   = (Test-Path $StopFlag)
    link        = (Test-Path $ProtoKey)
    old_startup_shortcut = (Test-Path $OldLnk)
    status_file = if (Test-Path $StatusF) { Get-Content $StatusF -Raw | ConvertFrom-Json } else { $null }
    agent_log   = Join-Path $LogDir ("agent-{0:yyyyMMdd}.log" -f (Get-Date))
    control_log = Join-Path $LogDir ("control-{0:yyyyMMdd}.log" -f (Get-Date))
  } | ConvertTo-Json -Depth 4
}
function Invoke-Install {
  $me = "$env:USERDOMAIN\$env:USERNAME"
  $action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "$PsArgs supervise" -WorkingDirectory $Dir
  $trigger   = @((New-ScheduledTaskTrigger -AtLogOn -User $me),
                 # watchdog: brings a crashed supervisor back; a no-op while one runs (mutex) or after Stop (flag)
                 (New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 5)))
  $principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Limited
  $settings  = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) `
                 -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
                 -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)
  Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings `
    -Description 'Keeps the AFREET PC agent running (Internal Testing Google re-authentication). Managed by agent-control.ps1.' -Force | Out-Null

  New-Item "$ProtoKey\shell\open\command" -Force | Out-Null
  Set-ItemProperty $ProtoKey -Name '(default)' -Value 'URL:Afreet PC agent'
  Set-ItemProperty $ProtoKey -Name 'URL Protocol' -Value ''
  Set-ItemProperty "$ProtoKey\shell\open\command" -Name '(default)' -Value "powershell.exe $PsArgs -Url `"%1`""

  Remove-Item $OldLnk -Force -ErrorAction SilentlyContinue   # replaced by the scheduled task
  Write-Log 'installed' @{ task = $TaskName }
  'Installed: scheduled task "Afreet PC agent" (at log-on), afreet-agent: link for the Admin Panel buttons.'
  Invoke-Start
}
function Invoke-Uninstall {
  if (Get-Task) { Invoke-Stop | Out-Null; Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false }
  Remove-Item $ProtoKey -Recurse -Force -ErrorAction SilentlyContinue
  Remove-Item $OldLnk -Force -ErrorAction SilentlyContinue
  Remove-Item $StopFlag -Force -ErrorAction SilentlyContinue
  Write-Log 'uninstalled'
  'Uninstalled. Pairing, config, Chrome profile and logs were kept (unpair with: npm run agent:unpair).'
}

# ------------------------------------------------------------------ entry
if ($Url) {   # from the browser: accept exactly afreet-agent:start|stop|restart, nothing else
  if ($Url -notmatch '^afreet-agent:(?://)?(start|stop|restart)/?$') { Write-Log 'link_rejected'; exit 2 }
  $Action = $Matches[1]
  Write-Log 'link_used' @{ action = $Action }
}
trap { Write-Log 'script_error' @{ action = $Action; message = "$_"; line = $_.InvocationInfo.ScriptLineNumber }; break }
switch ($Action) {
  'supervise' { Invoke-Supervise }
  'start'     { Invoke-Start }
  'stop'      { Invoke-Stop }
  'restart'   { Invoke-Stop | Out-Null; Invoke-Start }
  'status'    { Get-AgentStatus }
  'install'   { Invoke-Install }
  'uninstall' { Invoke-Uninstall }
  default     { throw "unknown action '$Action' (install | uninstall | start | stop | restart | status)" }
}
