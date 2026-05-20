@echo off
set "GODOT_EXE=E:\Godot\Godot_v4.6.2-stable_win64.exe"
set "PROJECT_DIR=%~dp0godot"

if not exist "%GODOT_EXE%" (
  echo Godot was not found at "%GODOT_EXE%".
  echo Update GODOT_EXE in this file if Godot is installed somewhere else.
  pause
  exit /b 1
)

start "" "%GODOT_EXE%" --path "%PROJECT_DIR%"
