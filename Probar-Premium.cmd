@echo off
cd /d "%~dp0"
where py >nul 2>&1
if errorlevel 1 (
  python -I tools\serve_web_qa.py --preview --premium
) else (
  py -3 -I tools\serve_web_qa.py --preview --premium
)
pause
