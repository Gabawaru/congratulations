@echo off
rem Lance Nuit Blanche (solo ou multijoueur)
start "" "%~dp0tools\godot\Godot_v4.7.2-stable_win64.exe" --path "%~dp0game" res://scenes/nuit_menu.tscn
