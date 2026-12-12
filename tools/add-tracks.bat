@echo off
setlocal enabledelayedexpansion
rem Convert audio files (mp3, m4a, flac, wav, ...) to numbered .ogg files
rem inside a Music Playlists folder. Requires ffmpeg in PATH.
rem
rem Usage:
rem   tools\add-tracks.bat fights "C:\Music\track1.mp3" "C:\Music\track2.m4a"
rem   tools\add-tracks.bat all "C:\Music\*.mp3"
rem
rem Playlists: fights, bosses, finale, underworld, underworld_bosses, all

if "%~2"=="" (
    echo Usage: %~nx0 ^<playlist^> ^<file1^> [file2 ...]
    echo Playlists: fights, bosses, finale, underworld, underworld_bosses, all
    exit /b 1
)

set "PLAYLIST=%~1"
shift
set "VALID="
for %%P in (fights bosses finale underworld underworld_bosses all) do (
    if /i "%PLAYLIST%"=="%%P" set "VALID=1"
)
if not defined VALID (
    echo Unknown playlist "%PLAYLIST%".
    exit /b 1
)

where ffmpeg >nul 2>&1 || (
    echo ffmpeg is required. Install it and add it to PATH.
    exit /b 1
)

for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "DEST=%ROOT%\assets\audio\%PLAYLIST%"
if not exist "%DEST%" mkdir "%DEST%"

set /a NEXT=1
:find_free
if exist "%DEST%\!NEXT!.ogg" set /a NEXT+=1 & goto find_free
if exist "%DEST%\!NEXT!.wav" set /a NEXT+=1 & goto find_free

:loop
if "%~1"=="" goto done
for %%F in ("%~1") do (
    if !NEXT! gtr 64 (
        echo Playlist is full ^(64 tracks^).
        exit /b 1
    )
    ffmpeg -v error -y -i "%%~fF" -vn -c:a libvorbis -q:a 6 "%DEST%\!NEXT!.ogg" || exit /b 1
    echo %%~nxF -^> assets\audio\%PLAYLIST%\!NEXT!.ogg
    set /a NEXT+=1
    call :advance
)
shift
goto loop

:advance
if exist "%DEST%\!NEXT!.ogg" set /a NEXT+=1 & goto advance
if exist "%DEST%\!NEXT!.wav" set /a NEXT+=1 & goto advance
exit /b 0

:done
echo Done. Open Mods -^> Apply ^& Restart in Eclipse.
