@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Xonar STX Noise Patcher 1.0.0
set "actionSwitch="
if defined XONAR_RESTORE_ONLY set "actionSwitch=-RestoreOnly"
set "guide=%~dp0patcher\Start.ps1"
if not exist "%guide%" goto incomplete
if not exist "%~dp0patcher\Xonar.ps1" goto incomplete
if /i not "%PROCESSOR_ARCHITECTURE%"=="AMD64" goto architecture
set "attempted="
:find
set "shell=%ProgramFiles%\PowerShell\7\pwsh.exe"
if not exist "%shell%" goto alias
call :version
if "%errorlevel%"=="0" goto run
:alias
set "shell=%LocalAppData%\Microsoft\WindowsApps\pwsh.exe"
if not exist "%shell%" goto missing
call :version
if "%errorlevel%"=="0" goto run
:missing
if defined attempted goto manual
if not exist "%LocalAppData%\Microsoft\WindowsApps\winget.exe" goto manual
echo.
echo   Microsoft PowerShell
echo   --------------------
echo   You need PowerShell 7.4 or later for x64.
echo   WinGet can install the Microsoft package.
echo   Read the terms before you approve the installation.
echo.
"%SystemRoot%\System32\choice.exe" /C YN /N /M "Install or update PowerShell now? [Y/N] "
if not "%errorlevel%"=="1" goto stop
set "attempted=yes"
"%LocalAppData%\Microsoft\WindowsApps\winget.exe" install --id Microsoft.PowerShell --exact --source winget --architecture x64 --installer-type wix --interactive
if not "%errorlevel%"=="0" goto manual
goto find
:run
rem Normal PowerShell policy still applies to both script files.
rem Only scripts with the expected hashes can be offered for individual approval.
"%shell%" -NoLogo -NoProfile -Command ^
  "$ErrorActionPreference='Stop'; try {" ^
  "$policy=Get-ExecutionPolicy; $root=Split-Path -LiteralPath $env:guide;" ^
  "if ($policy -in 'AllSigned','Restricted') { throw ('PowerShell policy is '+$policy+'. This unsigned package cannot run. Contact your administrator. No policy was changed.') };" ^
  "$expected=[ordered]@{ 'Start.ps1'='6E3C4095EAAE5DCA1CC1C1C53CC5C6ACAE78821E18433AE9B4304A362EA6E20B'; 'Xonar.ps1'='26AACE3A0AA77A6C00F4730095FE94259ABC0CEE0841F62C9511B9B692F14C73' };" ^
  "function Test-PackageFile($name) {" ^
  "  $path=Join-Path $root $name; $file=Get-Item -LiteralPath $path -Force;" ^
  "  if ($file.LinkType -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $expected[$name]) {throw ('Unexpected '+$name+'. Extract a fresh copy from the project repository.')};" ^
  "  if ($policy -ne 'RemoteSigned') {return};" ^
  "  $zone=Get-Item -LiteralPath $path -Stream * | Where-Object Stream -eq 'Zone.Identifier';" ^
  "  if (!$zone) {return};" ^
  "  $ids=@(Get-Content -LiteralPath $path -Stream Zone.Identifier | Where-Object {$_ -match '^\s*ZoneId\s*='});" ^
  "  if ($ids.Count -ne 1 -or $ids[0] -notmatch '^\s*ZoneId\s*=\s*[0-3]\s*$') {throw ('Cannot approve the download zone for '+$name+'. See patcher\GUIDE.md.')};" ^
  "  if ($ids[0] -match '=\s*3\s*$') {return $name}" ^
  "};" ^
  "if ((Get-Item -LiteralPath $root -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Extract the package into a regular local folder.'};" ^
  "$marked=@(foreach ($name in $expected.Keys) {Test-PackageFile $name});" ^
  "if ($marked.Count) {" ^
  "  if ((Get-ExecutionPolicy -Scope MachinePolicy) -ne 'Undefined' -or (Get-ExecutionPolicy -Scope UserPolicy) -ne 'Undefined') {throw 'Your organization manages script policy. Contact your administrator.'};" ^
  "  Write-Host ''; Write-Host '  Download check' -ForegroundColor Cyan; Write-Host '  --------------';" ^
  "  Write-Host '  The scripts match the checksums in run-patch.cmd.'; Write-Host '  Windows marked these files as downloads.'; Write-Host '';" ^
  "  Write-Host $root; Write-Host ($marked -join ', '); Write-Host '';" ^
  "  Write-Host '  Continue only if you trust the source of this package.'; Write-Host '  github.com/ugcity/xonar-stx-noise-patcher'; Write-Host '';" ^
  "  Write-Host '  Setup will remove the download mark from these scripts only.'; Write-Host '  Setup will not change the PowerShell policy.'; Write-Host '  Press Enter to cancel.'; Write-Host '';" ^
  "  if ((Read-Host '  Unblock the listed scripts and continue? [Y/N]') -ine 'y') {Write-Host '  Cancelled. No scripts unblocked.'; exit 20};" ^
  "  foreach ($name in $marked) {" ^
  "    if ((Test-PackageFile $name) -ne $name) {throw 'File changed during confirmation. Stop and check the package.'};" ^
  "    Unblock-File -LiteralPath (Join-Path $root $name)" ^
  "  };" ^
  "  foreach ($name in $expected.Keys) {if (Test-PackageFile $name) {throw 'Download mark remains. See patcher\GUIDE.md.'}};" ^
  "  Write-Host 'Download check complete. Continuing setup.'" ^
  "}; exit 0" ^
  "} catch {Write-Host ('Startup stopped: '+$_.Exception.Message) -ForegroundColor Red; exit 21}"
set "result=%errorlevel%"
if "%result%"=="20" goto end
if not "%result%"=="0" goto startupstop
"%shell%" -NoLogo -NoProfile -File "%guide%" -StartPin 6E3C4095EAAE5DCA1CC1C1C53CC5C6ACAE78821E18433AE9B4304A362EA6E20B %actionSwitch%
set "result=%errorlevel%"
if "%result%"=="30" exit /b 0
if "%result%"=="0" goto end
echo.
echo   Setup stopped.
echo.
echo   If setup stopped during a driver change, read patcher\RECOVERY.md.
echo   Do this before you restart Windows.
echo.
echo   If Windows blocked a script, check the source of the ZIP file.
echo   Read the requirements in patcher\GUIDE.md.
goto end
:startupstop
echo.
echo   Setup did not change the driver.
echo   Read the startup checks in patcher\GUIDE.md.
goto end
:incomplete
echo   Extract the whole ZIP first.
echo   Keep both command files next to the patcher folder.
goto stop
:architecture
echo   This package requires Windows 11 x64.
echo   Use the 64-bit version of File Explorer.
goto stop
:manual
echo.
echo   Install Microsoft PowerShell 7.4 or later for x64.
echo https://learn.microsoft.com/powershell/scripting/install/install-powershell-on-windows
echo   Use the default installation folder.
echo   Then double-click this command file again.
:stop
set "result=1"
:end
echo.
pause
exit /b %result%
:version
"%shell%" -NoLogo -NoProfile -NonInteractive -Command "if ($PSVersionTable.PSVersion -lt [version]'7.4' -or -not [Environment]::Is64BitProcess) {exit 1} else {exit 0}"
exit /b %errorlevel%
