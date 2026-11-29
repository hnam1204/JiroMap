@echo off
cd /d "%~dp0"
echo ========================================================
echo   JIRO MAP: Khoi chay Web Server tai http://localhost:3000
echo ========================================================
cd build\web
python -m http.server 3000
