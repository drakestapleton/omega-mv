@echo off
rem SPDX-License-Identifier: MIT
rem Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
rem check.cmd: the Windows check, for a plain Windows 10 or 11 PC. Put omc.exe, omc-win.om, host.om and this
rem file in one empty folder and run it. It needs nothing installed and no administrator rights, writes only in
rem that folder, uses only the loopback network address, and prints PASS or FAIL for each step.
setlocal
cd /d "%~dp0"
set bad=0
ver
omc.exe --target x86win --out host.exe < host.om
if errorlevel 1 (echo FAIL omc.exe compiles host.om & exit /b 1) else echo PASS omc.exe compiles host.om
host.exe
if errorlevel 1 (echo FAIL host words & set bad=1) else echo PASS host words
host.exe trap
if %errorlevel%==103 (echo PASS trap status) else (echo FAIL trap status & set bad=1)
host.exe args "" "two words" end\
omc.exe < omc-win.om > omc2.exe
fc /b omc.exe omc2.exe > nul
if errorlevel 1 (echo FAIL omc.exe rebuilds itself & set bad=1) else echo PASS omc.exe rebuilds itself
if %bad%==0 (echo ALL PASS) else echo SOME FAILED
exit /b %bad%
