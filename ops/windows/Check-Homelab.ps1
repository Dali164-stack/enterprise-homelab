$ErrorActionPreference = 'SilentlyContinue'
$root = 'D:\HomelabBackups'
$log = Join-Path $root 'ops.log'
$vmrun = 'C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe'
$vmList = @(& $vmrun list 2>$null)
$checks = @(
  @{name='pfSense HTTPS'; uri='https://192.168.100.1/'; insecure=$true},
  @{name='Nginx Proxy Manager'; uri='http://192.168.100.11/'; insecure=$false},
  @{name='Grafana health'; uri='http://192.168.100.11:3000/api/health'; insecure=$false},
  @{name='Gitea API'; uri='http://192.168.100.11:3001/api/v1/version'; insecure=$false},
  @{name='Keycloak discovery'; uri='http://192.168.100.11:8080/realms/homelab/.well-known/openid-configuration'; insecure=$false},
  @{name='Portainer status'; uri='http://192.168.100.11:9000/api/status'; insecure=$false},
  @{name='Prometheus ready'; uri='http://192.168.100.11:9090/-/ready'; insecure=$false},
  @{name='Node Exporter'; uri='http://192.168.100.11:9100/metrics'; insecure=$false},
  @{name='Uptime Kuma'; uri='http://192.168.100.11:3002/'; insecure=$false},
  @{name='ntfy health'; uri='http://192.168.100.11:8090/v1/health'; insecure=$false}
)
$results=@();foreach($c in $checks){if($c.insecure){$code=& curl.exe -k -sS -o NUL -w '%{http_code}' --max-time 6 $c.uri 2>$null;if($LASTEXITCODE -eq 0 -and $code -match '^2|^3'){$results+=@{name=$c.name;ok=$true;status=[int]$code}}else{$results+=@{name=$c.name;ok=$false;status=$code}};continue};try{$r=Invoke-WebRequest -Uri $c.uri -Method Get -TimeoutSec 6 -MaximumRedirection 2 -UseBasicParsing;$results+=@{name=$c.name;ok=([int]$r.StatusCode -ge 200 -and [int]$r.StatusCode -lt 400);status=[int]$r.StatusCode}}catch{$s=$null;if($_.Exception.Response){$s=[int]$_.Exception.Response.StatusCode};$results+=@{name=$c.name;ok=$false;status=$s}}}
$report=@{time=(Get-Date).ToString('o');vms=@{pfSense=[bool]($vmList -match 'Edge-Firewall-pfSense.vmx');ubuntu=[bool]($vmList -match 'Compute-Server-Ubuntu.vmx')};checks=$results;ok=(@($results|Where-Object{-not $_.ok}).Count -eq 0)}
$file=Join-Path $root ('status-'+(Get-Date -Format 'yyyyMMdd')+'.json');$report|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $file -Encoding utf8;Add-Content -LiteralPath $log -Value "$(Get-Date -Format o) HEALTH ok=$($report.ok) endpoints=$(@($results|Where-Object{$_.ok}).Count)/$($results.Count)"
$md=Join-Path $root ('daily-report-'+(Get-Date -Format 'yyyyMMdd')+'.md');$lines=@('# Homelab daily report','',"Generated: $($report.time)",'',"VMs: pfSense=$($report.vms.pfSense), Ubuntu=$($report.vms.ubuntu)",'','| Check | State | HTTP |','|---|---|---:|');foreach($c in $results){$state=if($c.ok){'OK'}else{'ATTENTION'};$lines+="| $($c.name) | $state | $($c.status) |"};$lines+="`nOverall: $(if($report.ok){'OK'}else{'ATTENTION REQUIRED'})";Set-Content -LiteralPath $md -Value $lines -Encoding utf8
