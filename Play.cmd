@echo off
rem Starts the game with the Godot version installed by winget. Add -e to open the editor.
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do (
  for %%F in ("%%D\Godot_v*_win64.exe") do (
    start "" "%%F" --path "%~dp0." %*
    exit /b
  )
)
echo Godot was not found. Install it with: winget install GodotEngine.GodotEngine
pause
