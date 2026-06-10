@echo off
setlocal EnableExtensions
cd /d "%~dp0"

rem Portable Node (zip extract) — path is relative to this repo folder
set "NODE_DIR=%~dp0node\node-v22.14.0-win-x64"
if not exist "%NODE_DIR%\node.exe" (
  echo ERROR: node.exe not found at:
  echo   %NODE_DIR%
  echo Edit NODE_DIR in ingest-corpus.bat if your folder name differs.
  exit /b 1
)

set "PATH=%NODE_DIR%;%PATH%"

echo === Node ===
node -v
rem npm is a .cmd: must use CALL or the parent .bat exits and never reaches npm install / ingest
call npm -v
echo.

echo === npm install ===
call npm install
if errorlevel 1 exit /b 1

echo.
echo === Repository corpus ^(data\copilot\evidence-corpus.json^) ===
call npm run ingest
if errorlevel 1 exit /b 1

echo.
echo === Network corpus ^(data\copilot\evidence-corpus.network.json^) ===
echo If this fails: set EVIDENCE_SCAN_ROOT in .env, map the share, or ignore if you only use the repo pool.
call npm run ingest:network
if errorlevel 1 (
  echo.
  echo WARNING: Network ingest failed ^(optional^). Repository corpus is still updated.
  echo Fix .env EVIDENCE_SCAN_ROOT or pass a folder as the first argument to npm run ingest:network.
  exit /b 0
)

echo.
echo Done: repository and network corpora built.
exit /b 0
