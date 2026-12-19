@echo off
cd /d "%~dp0"
echo [1/2] Paketler indiriliyor...
call npm install
echo.
echo [2/2] exe olusturuluyor (birkac dakika surebilir)...
call npm run build
echo.
echo Bitti! "dist" klasorundeki DynamicIsland.exe dosyasi hazir.
pause
