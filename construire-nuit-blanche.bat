@echo off
rem Construit Save them FNAF Edition (le mode Nuit Blanche du projet) en jeu autonome :
rem   construire-nuit-blanche.bat [pc^|android^|ios^|decors]
rem   pc      : build\save-them-pc\SaveThem.exe + SaveThem.pck (dossier a copier ou zipper tel quel)
rem   android : build\save-them-android\SaveThem.apk (a copier sur le telephone)
rem   ios     : build\save-them-ios\ (projet Xcode, a compiler et signer sur un Mac)
rem   decors  : refait les decors, la ville, les personnages, musiques et images prepares (game\assets\baked,
rem             hors de git) ; a lancer s'ils manquent. Compter une heure, il faut Blender 5.1, Python et ffmpeg.
rem Utilise le Godot d'export de tools\godot\export : modeles d'export Godot 4.7.2, SDK Android
rem et JDK 17 y sont deja regles (tools\godot\export\editor_data).
setlocal
set "ROOT=%~dp0"
set "EXPORT=%ROOT%tools\godot\export"
set "GODOT=%EXPORT%\Godot_v4.7.2-stable_win64_console.exe"
set "TEMPLATES=%EXPORT%\editor_data\export_templates\4.7.2.stable"
set "TARGET=%~1"
if "%TARGET%"=="" set "TARGET=pc"
if /i "%TARGET%"=="decors" goto decors
if not exist "%GODOT%" goto no_export_godot
if not exist "%TEMPLATES%\version.txt" goto no_templates
set "KIND=mobile"
if /i "%TARGET%"=="pc" set "KIND=pc"
if /i not "%TARGET%"=="pc" if /i not "%TARGET%"=="android" if /i not "%TARGET%"=="ios" goto unknown
"%GODOT%" --headless --path "%ROOT%game" --script res://addons/nuit_export/check.gd -- %KIND%
if errorlevel 1 goto no_decors
goto %TARGET%

:pc
set "OUT=%ROOT%build\save-them-pc"
if not exist "%OUT%" mkdir "%OUT%"
"%GODOT%" --headless --path "%ROOT%game" --export-release "PC" "%OUT%\SaveThem.exe"
if errorlevel 1 goto failed
if not exist "%OUT%\SaveThem.pck" goto failed
copy /y "%ROOT%tools\nuit-export\LISEZ-MOI.txt" "%OUT%\LISEZ-MOI.txt" >nul
echo.
echo Pret : %OUT%\SaveThem.exe
goto end

:android
set "OUT=%ROOT%build\save-them-android"
if not exist "%OUT%" mkdir "%OUT%"
rem Version "release" (plus rapide) signee avec la cle de debogage Android standard :
rem c'est suffisant pour une installation a la main, sans Play Store.
set "GODOT_ANDROID_KEYSTORE_RELEASE_PATH=%EXPORT%\editor_data\keystores\debug.keystore"
set "GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey"
set "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android"
"%GODOT%" --headless --path "%ROOT%game" --export-release "Android" "%OUT%\SaveThem.apk"
if errorlevel 1 goto failed
if not exist "%OUT%\SaveThem.apk" goto failed
rem Le .idsig ne sert qu'a "adb install --incremental" : inutile pour installer a la main.
if exist "%OUT%\SaveThem.apk.idsig" del "%OUT%\SaveThem.apk.idsig"
copy /y "%ROOT%tools\nuit-export\LISEZ-MOI.txt" "%OUT%\LISEZ-MOI.txt" >nul
echo.
echo Pret : %OUT%\SaveThem.apk (a copier sur le telephone puis ouvrir pour l'installer)
goto end

:ios
set "OUT=%ROOT%build\save-them-ios"
if not exist "%OUT%" mkdir "%OUT%"
"%GODOT%" --headless --path "%ROOT%game" --export-release "iOS" "%OUT%\SaveThem.ipa"
if errorlevel 1 goto failed
copy /y "%ROOT%tools\nuit-export\LISEZ-MOI.txt" "%OUT%\LISEZ-MOI.txt" >nul
echo.
echo Pret : projet Xcode dans %OUT% (a ouvrir sur un Mac, voir LISEZ-MOI)
goto end

:decors
set "GODOT=%ROOT%tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" goto no_export_godot
for %%L in (salon pizzeria backroom niveau0 jeux piscines ecole parking) do (
  "%GODOT%" --headless --path "%ROOT%game" --script res://addons/nuit_bake/bake.gd -- --level=%%L
  if errorlevel 1 goto failed
)
"%GODOT%" --headless --path "%ROOT%game" --script res://addons/nuit_bake/cast.gd
if errorlevel 1 goto failed
rem La ville du mode histoire : ses textures dessinees par un script, puis sa lumiere par Blender.
if not exist "%ROOT%game\assets\textures\ville" python "%ROOT%tools\make_town_textures.py"
if errorlevel 1 goto failed
"%GODOT%" --headless --path "%ROOT%game" --script res://addons/nuit_bake/town_bake.gd
if errorlevel 1 goto failed
python "%ROOT%tools\make_night_music.py"
if errorlevel 1 goto failed
"%GODOT%" --path "%ROOT%game" --script res://addons/nuit_bake/pictures.gd
if errorlevel 1 goto failed
"%GODOT%" --path "%ROOT%game" --script res://addons/nuit_bake/town_picture.gd
if errorlevel 1 goto failed
echo.
echo Pret : game\assets\baked. Tu peux lancer construire-nuit-blanche.bat pc, android ou ios.
goto end

:unknown
echo Cible inconnue : %TARGET% (pc, android, ios ou decors)
exit /b 2

:no_decors
echo Il manque des fichiers prepares (liste ci-dessus). Lance d'abord : construire-nuit-blanche.bat decors
exit /b 4

:no_export_godot
echo Le Godot d'export est absent (%GODOT%).
exit /b 3

:no_templates
echo Les modeles d'export Godot 4.7.2 ne sont pas installes (%TEMPLATES%).
exit /b 3

:failed
echo L'export a echoue (voir les messages ci-dessus).
exit /b 1

:end
endlocal
