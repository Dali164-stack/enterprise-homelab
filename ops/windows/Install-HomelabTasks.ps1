$ErrorActionPreference = 'Stop'
$runtime = Join-Path $env:LOCALAPPDATA 'HomelabOps'
$source = $PSScriptRoot
New-Item -ItemType Directory -Force -Path $runtime | Out-Null
foreach ($name in @('Start-Homelab.ps1', 'Check-Homelab.ps1', 'Pull-HomelabBackup.ps1')) {
    Copy-Item -LiteralPath (Join-Path $source $name) -Destination (Join-Path $runtime $name) -Force
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1) -MultipleInstances IgnoreNew
$onLogon = New-ScheduledTaskTrigger -AtLogOn -User $identity
$repeat = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 2) -RepetitionDuration (New-TimeSpan -Days 3650)

$jobs = @(
    @{ Name = 'Homelab 9-to-5 startup'; Script = 'Start-Homelab.ps1' },
    @{ Name = 'Homelab health and daily report'; Script = 'Check-Homelab.ps1' },
    @{ Name = 'Homelab encrypted backup copy'; Script = 'Pull-HomelabBackup.ps1' }
)
foreach ($job in $jobs) {
    $path = Join-Path $runtime $job.Script
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$path`""
    Register-ScheduledTask -TaskName $job.Name -Action $action -Trigger @($onLogon, $repeat) -Settings $settings -Principal $principal -Force | Out-Null
}
Get-ScheduledTask -TaskName ($jobs.Name) | Select-Object TaskName, State
