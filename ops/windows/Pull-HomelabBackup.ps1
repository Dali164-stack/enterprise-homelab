$ErrorActionPreference = 'Stop'
$root = 'D:\HomelabBackups'
$key = Join-Path $env:LOCALAPPDATA 'HomelabOps\Secrets\backup-copy-key'
$server = 'sysadmin@192.168.100.11'
$log = Join-Path $root 'ops.log'
$tmp = Join-Path $root 'incoming.tmp'
$err = Join-Path $root 'incoming.err'
function Note([string]$message) { Add-Content -LiteralPath $log -Value "$(Get-Date -Format o) BACKUP-COPY $message" }
if (-not (Test-Path -LiteralPath $key)) { Note 'failed: protected SSH key missing.'; exit 1 }
$cmd = 'ssh -T -i "' + $key + '" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=10 ' + $server + ' > "' + $tmp + '" 2> "' + $err + '"'
cmd.exe /d /c $cmd
if ($LASTEXITCODE -ne 0) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue; Note 'server unavailable; encrypted copy will retry on the next scheduled run.'; exit 1 }
$members = & tar.exe -tf $tmp 2>$null
if ($LASTEXITCODE -ne 0 -or -not ($members -match 'homelab-restic/config')) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue; Note 'archive validation failed; no copy was retained.'; exit 1 }
$hash = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
$previous = Get-ChildItem $root -Filter 'homelab-*.tar' | Sort-Object Name -Descending | Select-Object -First 1
if ($previous -and (Get-FileHash -LiteralPath $previous.FullName -Algorithm SHA256).Hash -eq $hash) { Remove-Item $tmp -Force; Remove-Item $err -Force -ErrorAction SilentlyContinue; Note 'repository unchanged since last verified copy.'; exit 0 }
$name = 'homelab-' + (Get-Date -Format 'yyyyMMdd-HHmm') + '.tar'
Move-Item -LiteralPath $tmp -Destination (Join-Path $root $name) -Force
Get-ChildItem $root -Filter 'homelab-*.tar' | Sort-Object Name -Descending | Select-Object -Skip 3 | Remove-Item -Force
Remove-Item $err -Force -ErrorAction SilentlyContinue
Note "verified encrypted repository copy created: $name ($((Get-Item (Join-Path $root $name)).Length) bytes)."
