@echo off
setlocal
set "GODOT_CONSOLE=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT_CONSOLE%" (
  echo Godot console executable not found: %GODOT_CONSOLE%
  exit /b 1
)

echo === [1/9] Core Rules Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_ad_rules.gd"
if errorlevel 1 exit /b 1

echo.
echo === [2/9] Phase 1 Architecture Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_phase1_architecture.gd"
if errorlevel 1 exit /b 1

echo.
echo === [3/9] Phase 2 AIPlayer Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_ai_player.gd"
if errorlevel 1 exit /b 1

echo.
echo === [4/9] Phase 3 UX/Modes/Tutorial Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_phase3_ux.gd"
if errorlevel 1 exit /b 1

echo.
echo === [5/9] Phase 4A Refactor / Graveyard UI Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_phase4a_refactor.gd"
if errorlevel 1 exit /b 1

echo.
echo === [6/9] VFX Event Metadata Regression Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_vfx_event_metadata.gd"
if errorlevel 1 exit /b 1

echo.
echo === [7/9] AI Train Axis Consistency Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_ai_train_axis.gd"
if errorlevel 1 exit /b 1

echo.
echo === [8/9] Authoritative Host / Server Validation Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_authoritative_host.gd"
if errorlevel 1 exit /b 1

echo.
echo === [9/9] Turn Playback UI Tests ===
"%GODOT_CONSOLE%" --headless --path "%~dp0." --script "res://scripts/tests/test_turn_playback.gd"
if errorlevel 1 exit /b 1

echo.
echo ALL GODOT HEADLESS TESTS PASSED.
endlocal
