@echo off
cd /d "%~dp0"
echo ========================================================
echo   JIROMAP: Build Web tu dong bo qua loi Unicode
echo ========================================================
flutter build web --release --no-tree-shake-icons
