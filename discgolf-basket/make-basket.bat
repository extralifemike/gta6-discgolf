@echo off
setlocal
rem Disc golf: builds the basket model from YOUR copy of GTA VI (the game's shop skateboard rack, reshaped).
rem The finished file is not shipped because it is made from the game's own files.
rem Needs: Python 3 (python.org) and vicerpf.exe (https://github.com/0x000NULL/vicerpf).
set "HERE=%~dp0"
for %%I in ("%HERE%..") do set "VODKA=%%~fI"
set "OUT=%VODKA%\mods\stream\discgolf\mint_skateboards_dsp_01a.zdr"

set "GAME="
if exist "%VODKA%\..\game\levels.rpf" for %%I in ("%VODKA%\..\game") do set "GAME=%%~fI"
if not defined GAME if exist "%VODKA%\..\levels.rpf" for %%I in ("%VODKA%\..") do set "GAME=%%~fI"
if not defined GAME (
  echo Disc golf: couldn't find levels.rpf next to the Vodka folder.
  set /p "GAME=Paste the GTA VI folder that holds levels.rpf, then press Enter: "
)
if not exist "%GAME%\levels.rpf" (
  echo Disc golf: no levels.rpf in "%GAME%". Nothing was changed.
  goto done
)

set "VICERPF="
if exist "%HERE%vicerpf.exe" set "VICERPF=%HERE%vicerpf.exe"
if not defined VICERPF for /f "delims=" %%I in ('where vicerpf.exe 2^>nul') do if not defined VICERPF set "VICERPF=%%I"
if not defined VICERPF (
  echo Disc golf: vicerpf.exe isn't in this folder.
  set /p "VICERPF=Paste the full path of vicerpf.exe, then press Enter: "
)
if not exist "%VICERPF%" (
  echo Disc golf: can't find "%VICERPF%". Put vicerpf.exe in this folder and run me again.
  goto done
)

set "PY="
py -3 -c "import sys" >nul 2>&1 && set "PY=py -3"
if not defined PY python -c "import sys" >nul 2>&1 && set "PY=python"
if not defined PY (
  echo Disc golf: Python 3 isn't installed. Get it from python.org, then run me again.
  goto done
)

if exist "%OUT%" copy /Y "%OUT%" "%OUT%.bak" >nul
echo Disc golf: building the basket. Game: "%GAME%"
%PY% -I "%HERE%discgolf_basket_v5.py" --game "%GAME%" --vicerpf "%VICERPF%" --out "%OUT%" > "%HERE%basket-log.txt" 2>&1
set "RC=%errorlevel%"
type "%HERE%basket-log.txt"
if not "%RC%"=="0" (
  echo Disc golf: the build failed. The log above is also in basket-log.txt.
) else (
  echo Disc golf: done. The basket is in mods\stream\discgolf. Start the game.
)
:done
pause
