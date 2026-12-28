# Copies the encrypted homelab backup to this PC every day.
# Run once in PowerShell:
#   powershell -ExecutionPolicy Bypass -File setup-pc-copy.ps1
$ErrorActionPreference = 'Stop'
$server = 'sysadmin@192.168.100.11'
$dir    = Join-Path $HOME 'HomelabBackups'
$key    = Join-Path $dir 'pc-copy-key'
$pull   = Join-Path $dir 'pull-backup.ps1'

New-Item -ItemType Directory -Force $dir | Out-Null
if (-not (Test-Path $key)) {
    cmd /c "ssh-keygen -q -t ed25519 -N `"`" -C homelab-pc-copy -f `"$key`""
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the key.' }
}
$pub = (Get-Content "$key.pub").Split(' ')
Write-Host 'Enter your server password to allow this PC to fetch the encrypted backup.'
ssh $server "/usr/local/sbin/homelab-backup allow-pc $($pub[0]) $($pub[1])"
if ($LASTEXITCODE -ne 0) { throw 'The server did not accept the key. Is install.sh done?' }

@'
$dir    = Split-Path -Parent $MyInvocation.MyCommand.Path
$log    = Join-Path $dir 'log.txt'
$tmp    = Join-Path $dir 'incoming.tmp'
$copies = @(Get-ChildItem $dir -Filter 'homelab-*.tar' | Sort-Object Name -Descending)
if ($copies.Count -and $copies[0].LastWriteTime -gt (Get-Date).AddHours(-20) -and $args[0] -ne 'now') { exit 0 }
function Note($text) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm')  $text" | Add-Content $log; Write-Host $text }
$key = Join-Path $dir 'pc-copy-key'
cmd /c "ssh -T -i `"$key`" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=10 SERVER > `"$tmp`" 2>nul"
if ($LASTEXITCODE -ne 0) { Remove-Item $tmp -ErrorAction SilentlyContinue; Note 'Server not reachable. It will try again later.'; exit 1 }
$list = @(cmd /c "tar -tf `"$tmp`" 2>nul")
if ($LASTEXITCODE -ne 0 -or -not ($list -match 'homelab-restic/config')) { Remove-Item $tmp; Note 'The copy was incomplete, so it was not kept.'; exit 1 }
$name = "homelab-$(Get-Date -Format 'yyyyMMdd-HHmm').tar"
Move-Item -Force $tmp (Join-Path $dir $name)
Get-ChildItem $dir -Filter 'homelab-*.tar' | Sort-Object Name -Descending | Select-Object -Skip 3 | Remove-Item
Note "Copied $name"
'@.Replace('SERVER', $server) | Set-Content -Encoding ascii $pull

$action   = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$pull`""
$trigger  = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 2)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'Homelab backup copy' -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null

powershell -NoProfile -ExecutionPolicy Bypass -File $pull now
if ($LASTEXITCODE -ne 0) { throw 'The first copy failed. Send Claude a screenshot.' }
Write-Host "ALL DONE. Copies are kept in $dir"
