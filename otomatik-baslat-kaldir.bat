@echo off
powershell -NoProfile -Command "Remove-Item ([Environment]::GetFolderPath('Startup')+'\DynamicIsland.lnk') -ErrorAction SilentlyContinue"
echo Otomatik baslatma kaldirildi.
pause
