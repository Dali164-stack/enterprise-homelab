$ErrorActionPreference = 'Continue'
$vmrun = 'C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe'
$vmDirectory = Join-Path $env:USERPROFILE 'Documents\Virtual Machines'
$firewall = Join-Path $vmDirectory 'Edge-Firewall-pfSense\Edge-Firewall-pfSense.vmx'
$compute = Join-Path $vmDirectory 'Compute-Server-Ubuntu\Compute-Server-Ubuntu.vmx'
$log = 'D:\HomelabBackups\ops.log'
function Note([string]$message) { Add-Content -LiteralPath $log -Value "$(Get-Date -Format o) $message" }
function Running([string]$path) { ((& $vmrun list 2>$null) -join "`n") -match [regex]::Escape($path) }
function Wait-Port([string]$address,[int]$port,[int]$seconds) { for($i=0;$i -lt $seconds;$i+=5){ if(Test-NetConnection $address -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue){return $true}; Start-Sleep -Seconds 5 }; return $false }
if(-not (Test-Path -LiteralPath $vmrun)){Note 'START deferred: VMware Workstation vmrun is unavailable.'; exit 1}
$vmnet = Get-NetAdapter -Name 'VMware Network Adapter VMnet1' -ErrorAction SilentlyContinue
if(-not $vmnet -or $vmnet.Status -ne 'Up'){Note 'START deferred: VMnet1 adapter is unavailable.'; exit 1}
$runningFw=Running $firewall; $runningCompute=Running $compute
if(-not $runningFw -or -not $runningCompute){
  $freeMb=(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1024
  if($freeMb -lt 4096){Note "START deferred: only $([math]::Round($freeMb)) MiB available; 4096 MiB is the safety threshold."; exit 0}
}
if(-not $runningFw){$r=& $vmrun start $firewall nogui 2>&1;if($LASTEXITCODE -eq 0){Note 'Started pfSense VM.'}else{Note 'pfSense start failed.'}}
if(-not (Wait-Port '192.168.100.1' 443 120)){Note 'pfSense HTTPS did not become reachable within 120 seconds.'}
if(-not (Running $compute)){$r=& $vmrun start $compute nogui 2>&1;if($LASTEXITCODE -eq 0){Note 'Started Ubuntu compute VM.'}else{Note 'Ubuntu start failed.'}}
if(Wait-Port '192.168.100.11' 3002 180){Note 'Ubuntu and Uptime Kuma are reachable.'}else{Note 'Ubuntu/Uptime Kuma did not become reachable within 180 seconds.'}
