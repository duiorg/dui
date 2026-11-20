$lnk = (New-Object -ComObject WScript.Shell).CreateShortcut("$env:USERPROFILE\Desktop\doui gallery.lnk")
$lnk.TargetPath = 'C:\doui\build\gallery.exe'
$lnk.WorkingDirectory = 'C:\doui'
$lnk.Save()
Remove-Item -Recurse -Force "$env:USERPROFILE\Desktop\doui gallery" -ErrorAction SilentlyContinue
Set-Content C:\doui\build\open.cmd "cd /d C:\doui`r`nstart `"`" C:\doui\build\gallery.exe"
schtasks /create /tn doui-open /tr C:\doui\build\open.cmd /sc once /st 23:59 /ru doui /it /f | Out-Null
schtasks /run /tn doui-open | Out-Null
