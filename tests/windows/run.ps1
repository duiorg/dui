param([string]$Exe = 'C:\doui\build\gallery.exe')
[Console]::InputEncoding = [Text.Encoding]::UTF8
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$steps = [Console]::In.ReadToEnd()
$dir = 'C:\doui\build\run'
New-Item -ItemType Directory -Force $dir, 'C:\doui\build\e2e' | Out-Null
Set-Content -NoNewline -Encoding UTF8 "$dir\steps.txt" $steps
Remove-Item "$dir\done.txt", "$dir\out.log" -ErrorAction SilentlyContinue
$job = @"
`$env:DOUI_DO = Get-Content -Raw -Encoding UTF8 '$dir\steps.txt'
Set-Location C:\doui
& '$Exe' 2>&1 | Out-File -Encoding UTF8 '$dir\out.log'
Set-Content '$dir\done.txt' `$LASTEXITCODE
"@
Set-Content -Encoding UTF8 "$dir\job.ps1" $job
schtasks /create /tn doui-run /tr "powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $dir\job.ps1" /sc once /st 23:59 /ru doui /it /f | Out-Null
schtasks /run /tn doui-run | Out-Null
$deadline = (Get-Date).AddMinutes(5)
while (-not (Test-Path "$dir\done.txt")) {
	if ((Get-Date) -gt $deadline) { "FAIL timeout"; schtasks /end /tn doui-run | Out-Null; exit 1 }
	Start-Sleep -Milliseconds 300
}
Get-Content -Encoding UTF8 "$dir\out.log"
exit [int](Get-Content "$dir\done.txt")
