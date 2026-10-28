@echo off
rem Lance le mode restaurant (jeu normal, pas d enregistrement)
start "" "%~dp0tools\godot\Godot_v4.7.2-stable_win64.exe" --path "%~dp0game" res://scenes/restaurant.tscn
