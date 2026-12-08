@echo off
setlocal
set "GODOT_CONSOLE=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT_CONSOLE%" (
  echo Godot console executable not found: %GODOT_CONSOLE%
  pause
  exit /b 1
)

set "TPL_DIR=%APPDATA%\Godot\export_templates\4.7.2.stable"
if not exist "%TPL_DIR%" (
  echo [안내] Godot 4.7.2.stable 내보내기 템플릿이 설치되어 있지 않습니다.
  echo Godot 에디터(open_godot_editor.bat) 실행 후:
  echo   상단 메뉴 [편집기] - [내보내기 템플릿 관리] - [다운로드 및 설치]
  echo 완료 후 이 스크립트를 다시 실행하세요.
  pause
  exit /b 1
)

if not exist "%~dp0..\build" mkdir "%~dp0..\build"
echo === Exporting Windows Desktop Release Build ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --export-release "Windows Desktop" "%~dp0..\build\CardChess.exe"
if errorlevel 1 (
  echo Export failed.
  pause
  exit /b 1
)

echo.
echo Export complete: %~dp0..\build\CardChess.exe
pause
endlocal
