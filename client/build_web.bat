@echo off
cd /d "%~dp0"
echo ========================================================
echo   JIRO MAP: Build Web tu dong bo qua loi Unicode
echo ========================================================
flutter build web --release --no-tree-shake-icons

if errorlevel 1 exit /b %errorlevel%

rem Flutter 3.41 can omit raw web files from the output in some Windows setups.
rem Copy the PWA shell and static assets so deployed builds keep branding intact.
copy /Y "web\manifest.json" "build\web\manifest.json" >nul
copy /Y "web\favicon.png" "build\web\favicon.png" >nul
xcopy /E /I /Y "web\icons" "build\web\icons" >nul
