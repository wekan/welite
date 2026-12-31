@echo off
rem WeKan-Lite build script - Windows (cmd.exe).
rem Cross-compiles src\wlhttp.lpr with FreePascal (fpc). See README.md / docs.
rem
rem Cross targets need the matching FPC cross build installed; missing toolchains make that
rem target fail (expected). Some targets are experimental in FPC (Linux s390x, AROS arm64).
rem
rem Env overrides:  set FPC=...   set FPCFLAGS=...   (e.g. set FPCFLAGS=-dWLDB_CLI)
setlocal enabledelayedexpansion
cd /d "%~dp0"

if "%FPC%"=="" set "FPC=fpc"
set "SRC=src\wlhttp.lpr"
set "OUTDIR=build"
set "BINDIR=build\bin"
set "ARCHROOT=build\arch"
set "BASEFLAGS=-O1 -Xs -Fusrc"

rem DOS 8.3 layout (see CLAUDE.md): each platform builds into build\arch\<code>\ (exe +
rem intermediates), then the executable is copied to build\bin\w<code>.exe. <code> is <=7 chars
rem so "w"+<code> stays <=8; every path component is <=8 chars.
rem parallel arrays: CPUn / OSn / FLAGSn / CODEn (<=7 chars) / LBLn
set "N=27"
set "CPU1=x86_64"    & set "OS1=linux"   & set "FLAGS1=-dWLDB_CLI"                    & set "CODE1=linx64"  & set "LBL1=Linux amd64"
set "CPU2=aarch64"   & set "OS2=linux"   & set "FLAGS2=-dWLDB_CLI"                    & set "CODE2=lina64"  & set "LBL2=Linux arm64"
set "CPU3=arm"       & set "OS3=linux"   & set "FLAGS3=-CaEABIHF -CfVFPV3 -dWLDB_CLI" & set "CODE3=linahf"  & set "LBL3=Linux armhf"
set "CPU4=arm"       & set "OS4=linux"   & set "FLAGS4=-Cparmv7a -CfVFPV3 -CaEABIHF -dWLDB_CLI"& set "CODE4=linav7"& set "LBL4=Linux armv7"
set "CPU5=s390x"     & set "OS5=linux"   & set "FLAGS5=-dWLDB_CLI"                    & set "CODE5=lins390" & set "LBL5=Linux s390x"
set "CPU6=powerpc"   & set "OS6=linux"   & set "FLAGS6=-dWLDB_CLI"                    & set "CODE6=linppc"  & set "LBL6=Linux ppc"
set "CPU7=powerpc64" & set "OS7=linux"   & set "FLAGS7=-Caelfv2 -dWLDB_CLI"           & set "CODE7=linp64l" & set "LBL7=Linux ppc64le"
set "CPU8=x86_64"    & set "OS8=darwin"  & set "FLAGS8=-dWLDB_CLI"                    & set "CODE8=macx64"  & set "LBL8=macOS amd64"
set "CPU9=aarch64"   & set "OS9=darwin"  & set "FLAGS9=-dWLDB_CLI"                    & set "CODE9=maca64"  & set "LBL9=macOS arm64"
set "CPU10=x86_64"   & set "OS10=freebsd"& set "FLAGS10=-dWLDB_CLI"                   & set "CODE10=fbsx64" & set "LBL10=FreeBSD amd64"
set "CPU11=aarch64"  & set "OS11=freebsd"& set "FLAGS11=-dWLDB_CLI"                   & set "CODE11=fbsa64" & set "LBL11=FreeBSD arm64"
set "CPU12=x86_64"   & set "OS12=netbsd" & set "FLAGS12=-dWLDB_CLI"                   & set "CODE12=nbsx64" & set "LBL12=NetBSD amd64"
set "CPU13=aarch64"  & set "OS13=netbsd" & set "FLAGS13=-dWLDB_CLI"                   & set "CODE13=nbsa64" & set "LBL13=NetBSD arm64"
set "CPU14=x86_64"   & set "OS14=openbsd"& set "FLAGS14=-dWLDB_CLI"                   & set "CODE14=obsx64" & set "LBL14=OpenBSD amd64"
set "CPU15=aarch64"  & set "OS15=openbsd"& set "FLAGS15=-dWLDB_CLI"                   & set "CODE15=obsa64" & set "LBL15=OpenBSD arm64"
set "CPU16=i386"     & set "OS16=win32"  & set "FLAGS16="                             & set "CODE16=winx86" & set "LBL16=Windows x86"
set "CPU17=x86_64"   & set "OS17=win64"  & set "FLAGS17="                             & set "CODE17=winx64" & set "LBL17=Windows amd64"
set "CPU18=i386"     & set "OS18=go32v2" & set "FLAGS18=-dWLDB_CLI"                  & set "CODE18=dos"    & set "LBL18=DOS"
set "CPU19=x86_64"   & set "OS19=haiku"  & set "FLAGS19=-dWLDB_CLI"                  & set "CODE19=haiku"  & set "LBL19=Haiku"
set "CPU20=m68k"     & set "OS20=amiga"  & set "FLAGS20=-dWLDB_CLI"                  & set "CODE20=ami68k" & set "LBL20=Amiga m68k"
set "CPU21=powerpc"  & set "OS21=amiga"  & set "FLAGS21=-dWLDB_CLI"                  & set "CODE21=amios4" & set "LBL21=AmigaOS 4.1 PPC"
set "CPU22=powerpc"  & set "OS22=morphos"& set "FLAGS22=-dWLDB_CLI"                  & set "CODE22=morphos"& set "LBL22=MorphOS"
set "CPU23=i386"     & set "OS23=aros"   & set "FLAGS23=-dWLDB_CLI"                  & set "CODE23=arosx86"& set "LBL23=AROS x86"
set "CPU24=x86_64"   & set "OS24=aros"   & set "FLAGS24=-dWLDB_CLI"                  & set "CODE24=arosx64"& set "LBL24=AROS amd64"
set "CPU25=aarch64"  & set "OS25=aros"   & set "FLAGS25=-dWLDB_CLI"                  & set "CODE25=arosa64"& set "LBL25=AROS arm64"
set "CPU26=m68k"     & set "OS26=aros"   & set "FLAGS26=-dWLDB_CLI"                  & set "CODE26=aros68k"& set "LBL26=AROS m68k"
set "CPU27=powerpc"  & set "OS27=aros"   & set "FLAGS27=-dWLDB_CLI"                  & set "CODE27=arosppc"& set "LBL27=AROS ppc"

if /I "%~1"=="all" goto allcli
if /I "%~1"=="--all" goto allcli
if /I "%~1"=="current" goto currentcli
if /I "%~1"=="--current" goto currentcli
if /I "%~1"=="help" goto help
if /I "%~1"=="--help" goto help

:allcli
for /L %%i in (1,1,%N%) do call :build %%i
echo == done ==
goto end

:currentcli
if not exist "%ARCHROOT%\current" mkdir "%ARCHROOT%\current"
if not exist "%BINDIR%" mkdir "%BINDIR%"
echo ^>^> Building for current platform  -^> %ARCHROOT%\current\wcurrent.exe
"%FPC%" %BASEFLAGS% %FPCFLAGS% -FU"%ARCHROOT%\current" -FE"%ARCHROOT%\current" -o"%ARCHROOT%\current\wcurrent.exe" "%SRC%"
if exist "%ARCHROOT%\current\wcurrent.exe" call :font
if exist "%ARCHROOT%\current\wcurrent.exe" copy /Y "%ARCHROOT%\current\wcurrent.exe" "%BINDIR%\wcurrent.exe" >nul
goto end

:help
echo Usage: build.bat [all^|current^|help]
echo   all     cross-compile every platform in the matrix
echo   current build for the host platform
echo   help    print this usage
echo Without an argument, the interactive menu is shown.
goto end

:menu
echo.
echo   WeKan-Lite build  (fpc: %FPC%)
echo   1) Build for current platform
echo   2) Build for all platforms
echo   3) Select platform and build for it
echo   4) Quit
set "C="
set /p "C=  Choice: "
if "%C%"=="1" goto current
if "%C%"=="2" goto all
if "%C%"=="3" goto select
if "%C%"=="4" goto end
echo   Pick 1-4.
goto menu

:current
if not exist "%ARCHROOT%\current" mkdir "%ARCHROOT%\current"
if not exist "%BINDIR%" mkdir "%BINDIR%"
echo ^>^> Building for current platform  -^> %ARCHROOT%\current\wcurrent.exe
"%FPC%" %BASEFLAGS% %FPCFLAGS% -FU"%ARCHROOT%\current" -FE"%ARCHROOT%\current" -o"%ARCHROOT%\current\wcurrent.exe" "%SRC%"
if exist "%ARCHROOT%\current\wcurrent.exe" call :font
if exist "%ARCHROOT%\current\wcurrent.exe" copy /Y "%ARCHROOT%\current\wcurrent.exe" "%BINDIR%\wcurrent.exe" >nul
goto menu

:all
for /L %%i in (1,1,%N%) do call :build %%i
echo == done ==
goto menu

:select
echo.
for /L %%i in (1,1,%N%) do echo   %%i) !LBL%%i!
set "S="
set /p "S=  Platform number (or 0 to cancel): "
if "%S%"=="0" goto menu
if "%S%"=="" goto menu
call :build %S%
goto menu

:build
rem %1 = platform index
set "i=%~1"
if "!CPU%i!"=="" ( echo   No such platform: %i & exit /b )
set "ARCH=%ARCHROOT%\!CODE%i!"
set "BIN=w!CODE%i!.exe"
if not exist "!ARCH!" mkdir "!ARCH!"
if not exist "%BINDIR%" mkdir "%BINDIR%"
echo ^>^> Building !LBL%i!  (-P!CPU%i! -T!OS%i! !FLAGS%i!)  -^> !ARCH!\!BIN!
"%FPC%" %BASEFLAGS% %FPCFLAGS% -P!CPU%i! -T!OS%i! !FLAGS%i! -FU"!ARCH!" -FE"!ARCH!" -o"!ARCH!\!BIN!" "%SRC%"
if exist "!ARCH!\!BIN!" call :font
if exist "!ARCH!\!BIN!" copy /Y "!ARCH!\!BIN!" "%BINDIR%\!BIN!" >nul
if exist "!ARCH!\!BIN!" if not exist "%OUTDIR%\all\!CODE%i!" mkdir "%OUTDIR%\all\!CODE%i!" >nul
if exist "!ARCH!\!BIN!" copy /Y "!ARCH!\!BIN!" "%OUTDIR%\all\!CODE%i!\!BIN!" >nul
if exist "!ARCH!\wlhttp.fpcres" copy /Y "!ARCH!\wlhttp.fpcres" "%OUTDIR%\all\!CODE%i!\wlhttp.fpcres" >nul
exit /b

:font
copy /Y "src\fonts\unifont.ttf.gz" "%BINDIR%\unifont.gz" >nul
copy /Y "src\fonts\unifont-upper.gz" "%BINDIR%\unifup.gz" >nul
copy /Y "src\fonts\UNIFONT-LICENSE.txt" "%BINDIR%\unifont.txt" >nul
exit /b

:end
endlocal
