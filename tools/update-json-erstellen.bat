@echo off
rem MC Update Center - erzeugt update.json fuer alle Projekte im EdgeTX-Ordner
rem (jedes Projekt mit einer update.src.json)
cd /d "%~dp0"
python make_update_json.py --all "..\.."
if errorlevel 1 (
  echo.
  echo FEHLER - siehe oben. Ist Python installiert? https://www.python.org
)
pause
