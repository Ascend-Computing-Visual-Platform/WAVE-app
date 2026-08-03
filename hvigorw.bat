@echo off
setlocal
set "WAVE_DEVECO_HOME=%DEVECO_STUDIO_HOME%"
if not defined WAVE_DEVECO_HOME set "WAVE_DEVECO_HOME=E:\DevEco Studio"
set "WAVE_HVIGOR=%WAVE_DEVECO_HOME%\tools\hvigor\bin\hvigorw.bat"
if not exist "%WAVE_HVIGOR%" (
  echo [WAVE] Hvigor not found: %WAVE_HVIGOR%
  echo Set DEVECO_STUDIO_HOME to your DevEco Studio installation directory.
  exit /b 2
)
set "NODE_HOME=%WAVE_DEVECO_HOME%\tools\node"
if not defined JAVA_HOME set "JAVA_HOME=%WAVE_DEVECO_HOME%\jbr"
if not defined DEVECO_SDK_HOME set "DEVECO_SDK_HOME=%WAVE_DEVECO_HOME%\sdk"
set "PATH=%NODE_HOME%;%JAVA_HOME%\bin;%PATH%"
set "WAVE_RELEASE_PARAM="
set "WAVE_RELEASE_BUILD="
set "WAVE_BUILD_MODE_TOKEN="
for %%W in (%*) do call :inspect_argument "%%~W"
if defined WAVE_RELEASE_BUILD call :configure_release
if errorlevel 1 exit /b %errorlevel%
call "%WAVE_HVIGOR%" %* %WAVE_RELEASE_PARAM%
exit /b %errorlevel%

:inspect_argument
if defined WAVE_BUILD_MODE_TOKEN if /I "%~1"=="release" set "WAVE_RELEASE_BUILD=1"
if /I "%~1"=="buildMode" set "WAVE_BUILD_MODE_TOKEN=1"
exit /b 0

:configure_release
if not defined WAVE_RELEASE_API_BASE_URL (
  echo BLOCKED: RELEASE_API_BASE_URL is not configured
  echo Set WAVE_RELEASE_API_BASE_URL to the real public HTTPS endpoint ending in /api/v1.
  exit /b 3
)
if /I not "%WAVE_RELEASE_API_BASE_URL:~0,8%"=="https://" (
  echo BLOCKED: WAVE_RELEASE_API_BASE_URL must use HTTPS
  exit /b 3
)
set "WAVE_RELEASE_PARAM=-p waveReleaseApiBaseUrl=%WAVE_RELEASE_API_BASE_URL%"
exit /b 0
