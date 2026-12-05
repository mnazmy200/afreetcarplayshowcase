# Kept for older links and shortcuts: everything now lives in agent-control.ps1.
#   start-agent.ps1             = agent-control.ps1 start
#   start-agent.ps1 -Install    = agent-control.ps1 install
#   start-agent.ps1 -Uninstall  = agent-control.ps1 uninstall
param([switch]$Install, [switch]$Uninstall)
$ctl = Join-Path $PSScriptRoot 'agent-control.ps1'
if ($Uninstall) { & $ctl uninstall } elseif ($Install) { & $ctl install } else { & $ctl start }
