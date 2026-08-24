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
call "%WAVE_HVIGOR%" %*
exit /b %errorlevel%
