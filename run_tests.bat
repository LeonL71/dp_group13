@echo off
rem Runs the headless test suite.
rem Usage: run_tests.bat [path\to\Godot_v4.7.2-stable_win64_console.exe]
rem (the console exe needs the matching Godot_v4.7.2-stable_win64.exe next to it)
setlocal
set "GODOT=%~1"
if "%GODOT%"=="" set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
echo === Refreshing the class cache (needed after scripts were added or removed) ===
"%GODOT%" --headless --path "%~dp0." --import
echo === Running tests ===
"%GODOT%" --headless --path "%~dp0." --script res://tests/run_tests.gd
echo Exit code: %ERRORLEVEL%
endlocal
