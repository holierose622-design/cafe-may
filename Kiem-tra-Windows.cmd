@echo off
setlocal
set "report=%TEMP%\CafeMay-Windows-%RANDOM%-%RANDOM%.json"
start "" /wait "%~dp0CafeMay.exe" --diagnostics "%report%"
if exist "%report%" (
  type "%report%"
  echo.
  echo Report: "%report%"
)
pause
