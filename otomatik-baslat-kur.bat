@echo off
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Startup')+'\DynamicIsland.lnk'); $s.TargetPath='%~dp0baslat.vbs'; $s.WorkingDirectory='%~dp0'; $s.Save()"
echo Tamam! Dynamic Island artik Windows ile birlikte acilacak.
pause
