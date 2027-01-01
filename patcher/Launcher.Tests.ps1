#requires -Version 7.4
# Offline workflow tests. Never run the launcher's entry point or the driver engine.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$source = Get-Content -LiteralPath "$PSScriptRoot\Start.ps1" -Raw
$functions = $source.Substring($source.IndexOf('function Confirm-Inputs')).Split('# Launcher entry')[0]
if (!$functions.StartsWith('function Confirm-Inputs') -or $functions.Contains('try { Start-Guide }')) { throw 'Unexpected launcher layout' }
. ([scriptblock]::Create($functions))
$engine = Join-Path $PSScriptRoot 'Xonar.ps1'
$manifest = Join-Path $PSScriptRoot 'profiles.csv'
$stockBase = '\SystemRoot\system32\drivers\'
$profiles = @(Import-Csv -LiteralPath $manifest)
$script:checks=0
function Assert-Case($condition, $description) {
    if (!$condition) { throw "Failed: $description" }
    $script:checks++
}
function Expect-Stop([scriptblock]$test, $pattern) {
    try { & $test | Out-Null }
    catch {
        if ($_.Exception.Message -notmatch $pattern) { throw }
        $script:checks++
        return
    }
    throw "Expected stop: $pattern"
}
function New-Snapshot($r) {
    [pscustomobject]@{ Name=$r.Service; Path=$stockBase+$r.Original; Legacy=$false; Record=$null; Files=@() }
}
function New-Status($r) {
    [pscustomobject]@{ Result='STOCK CONFIGURED'; Configured=$stockBase+$r.Original; StockHashOK=$true
        DeviceAndBindingOK=$true; DeviceProblemCodes='0'; ImageState='NotChecked'; BindingOK=$true; ServiceState='Running'; TestMode=$true; TrialIdentityOK=$false
        TrialHashOK=$false; CandidateOK=$false; RecordedRelease=$null; StageUtc=$null; RestoreUtc=$null
        SignedHash=$null; RecordedHash=$null; PendingHash=$null; ExpiryUtc=$null; LastBootUtc=[datetime]'2025-01-02' }
}
function Test-Detection($r) {
    $snapshot = New-Snapshot $r
    $device = [pscustomobject]@{Service=$r.Service; PNPDeviceID="PCI\VEN_13F6&DEV_8788&SUBSYS_$($r.Subsystem)&REV_01\MOCK"}
    $devices = @($device)
    $sysHash = $r.SYS_SHA256
    $infHash = $r.INF_SHA256
    function Get-CimInstance($ClassName,$Filter) { $devices }
    function Get-ItemProperty($LiteralPath) { @{Driver='test'; InfPath='oem1.inf'; DriverVersion=$r.Version} }
    function Get-FileHash($LiteralPath,$Algorithm) {
        if ($LiteralPath.EndsWith('.inf')) { return @{Hash=$infHash} }
        if (!$LiteralPath.EndsWith($r.Original)) { throw 'Wrong original' }
        return @{Hash=$sysHash}
    }
    $choices = @(Get-StockChoices $profiles @($snapshot))
    Assert-Case ($choices.Count -gt 0 -and $choices.Profile -contains $r.Profile) "Detect $($r.Profile)"
    $picked = Select-StockProfile $choices $r.Profile $false
    Assert-Case ($picked.Profile -ceq $r.Profile) 'Retain explicit profile'
    $sysHash = '0'*64
    Assert-Case (@(Get-StockChoices $profiles @($snapshot)).Count -eq 0) 'Reject changed SYS'
    $sysHash = $r.SYS_SHA256
    $infHash = '0'*64
    Assert-Case (@(Get-StockChoices $profiles @($snapshot)).Count -eq 0) 'Reject changed INF'
    $devices = @($device,$device)
    Expect-Stop { Get-StockChoices $profiles @($snapshot) } 'Keep the sound card installed'
    $devices = @($device)
    $device.PNPDeviceID = 'PCI\VEN_13F6&DEV_8788&SUBSYS_00001043\MOCK'
    Expect-Stop { Get-StockChoices $profiles @($snapshot) } 'Unsupported hardware'
}

Confirm-Inputs
$manifest = $engine
Expect-Stop { Confirm-Inputs } 'Unexpected Xonar.ps1'
$manifest = Join-Path $PSScriptRoot 'profiles.csv'
foreach ($p in $profiles) {
    Test-Detection $p
    $snap = New-Snapshot $p
    Assert-Case ($null -eq (Find-ExistingTrial $profiles @($snap))) 'No recorded trial'
    $snap.Files = @($p.Profile)
    Expect-Stop { Find-ExistingTrial $profiles @($snap) } 'Unrecorded'
    $snap.Record = @{profile=$p.Profile;hash='A'*64;thumb='B'*40;unsignedTarget='C'*64;stageUtc=[datetime]::UtcNow;expires=[datetime]::UtcNow.AddYears(1);restoreUtc=$null;release='1.0.0'} | ConvertTo-Json
    $prior = Find-ExistingTrial $profiles @($snap)
    Assert-Case ($prior.Phase -eq 'Record' -and $prior.Row.Profile -eq $p.Profile) 'Journal before redirect'
    $snap.Record = @{profile=$p.Profile.ToLowerInvariant();hash='A'*64;thumb='B'*40;unsignedTarget='C'*64;stageUtc=[datetime]::UtcNow;expires=[datetime]::UtcNow.AddYears(1);restoreUtc=$null;release='1.0.0'} | ConvertTo-Json
    $prior = Find-ExistingTrial $profiles @($snap)
    Assert-Case ($prior.Phase -eq 'Record' -and $prior.Row.Profile -ceq $p.Profile) 'Canonical row for lowercase manual trial'
    foreach($broken in '{','{}',(@{profile=$p.Profile;hash='bad'}|ConvertTo-Json)){
        $snap.Record=$broken
        Assert-Case ((Find-ExistingTrial $profiles @($snap)).Phase -eq 'Damaged') 'Damaged records require repair'
    }
    $snap.Path = $stockBase+$p.Trial
    $snap.Record = '{'
    $prior = Find-ExistingTrial $profiles @($snap)
    Assert-Case ($prior.Phase -eq 'Trial' -and $prior.Row.Profile -eq $p.Profile) 'Exact alternate recovers without journal'
    Assert-Case ((Get-NextAction Trial $null) -eq 'Restore') 'Restore without Status'
    $snap.Path = $stockBase+'unknown.sys'
    Expect-Stop { Find-ExistingTrial $profiles @($snap) } 'Unknown service path'
    $s = New-Status $p
    Assert-Case ((Get-NextAction Stock $s) -eq 'Stage') 'Stock action'
    $s.DeviceAndBindingOK=$false
    Expect-Stop { Get-NextAction Stock $s } 'failed the checks'
    $s.DeviceAndBindingOK=$true
    $s.PendingHash='0'*64
    Expect-Stop { Get-NextAction Stock $s } 'earlier patch'
    Expect-Stop { Get-NextAction Record $s } 'does not match'
    $s.TrialIdentityOK=$true
    $s.StageUtc=[datetime]'2025-01-01'
    Assert-Case ((Get-NextAction Record $s) -eq 'Restore') 'Interrupted redirect'
    $s.RestoreUtc=$s.LastBootUtc
    Assert-Case ((Get-NextAction Record $s) -eq 'Restart') 'Block early cleanup'
    $s.LastBootUtc=$s.RestoreUtc.AddMinutes(1)
    $s.Result='STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT'
    $s.RecordedHash='1'*64
    Expect-Stop { Get-NextAction Record $s } 'Unexpected leftover'
    $s.PendingHash=$s.RecordedHash
    Assert-Case ((Get-NextAction Record $s) -eq 'Clean') 'Recorded pending file'
    $s.PendingHash=$null
    $s.Result='STOCK CONFIGURED'
    Assert-Case ((Get-NextAction Record $s) -eq 'Clean') 'Record without leftover file'
    Write-Host "PASS $($p.Profile) profile and rollback decisions"
}
$both = @($profiles | Where-Object Profile -in 'ASUS_STX','Uni180a_STX')
$one = New-Snapshot $profiles[0]
$two = New-Snapshot $profiles[1]
$one.Path = $stockBase + $profiles[0].Trial
$two.Path = $stockBase + $profiles[1].Trial
Expect-Stop { Find-ExistingTrial $profiles @($one,$two) } 'Multiple patches'
$one = New-Snapshot $profiles[0]
$one.Legacy=$true
Expect-Stop { Find-ExistingTrial $profiles @($one) } 'earlier patch'
Expect-Stop { Select-StockProfile @() '' $false } 'No unique'
Expect-Stop { Select-StockProfile @($profiles[0],$profiles[1]) '' $false } 'No unique'
function Read-Host($message) { return $reply }
$reply='2'
Assert-Case ((Select-StockProfile $both '' $false).Profile -ceq 'Uni180a_STX') 'Explicit UNi alias'
$reply=''
Assert-Case ($null -eq (Select-StockProfile $both '' $false)) 'Enter cancels selection'
Assert-Case ((Select-StockProfile $both '' $true).Profile -ceq 'ASUS_STX') 'Equivalent driver can be checked without a prompt'

# Replace all system-facing functions for complete guided flows, including elevation.
function Get-ServiceSnapshot($Rows) { New-Snapshot $sample }
function Get-StockChoices($Rows, $Services) { $sample }
function Test-Administrator { $adminTest }
function Get-ItemProperty($LiteralPath) {
    if ($LiteralPath -ne 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State') { throw 'Unexpected registry path' }
    [void]$log.Add('Boot')
    @{UEFISecureBootEnabled=$secureBoot}
}
function Request-Administrator { throw 'Unexpected elevation' }
function Invoke-Engine($Row,$Action) {
    [void]$log.Add($Action)
    if ($Action -eq 'Status') { return $state }
    if ($Action -eq 'ReloadTrial') {
        $state | Add-Member -NotePropertyName LiveVerified -NotePropertyValue $true
        $state.Result='TRIAL VERIFIED AFTER DEVICE RELOAD'
    }
    if ($Action -eq 'Stage') {
        $state.Result='STAGED - RESTART REQUIRED'
        $state.TrialIdentityOK=$true
        $state.TrialHashOK=$true
        $state.CandidateOK=$true
        $state.Configured=$stockBase+$Row.Trial
    }
}
$sample=$profiles[1]
$state=New-Status $sample
$log=[Collections.Generic.List[string]]::new()
$CheckOnly=$true
$RestoreOnly=$false
function Read-ModeRecord { return $null }
function Confirm-StockPath($Row) {}
function Get-CimInstance { throw 'No live reads in tests' }
function Get-LoaderMode { [pscustomobject]@{Loader='mock';Mode='On'} }
function Save-ModeRecord { throw 'Unexpected record change' }
function Set-LoaderMode { throw 'Unexpected boot change' }
function Invoke-ModeChange { throw 'Unexpected administrator action' }
$adminTest=$true
$ProtectedSession=$true
$secureBoot=0

# Exercise the real boot decision and prerequisite flow without a registry, SDK or WinGet.
function Test-SetupPrompts {
    function Show-TestModeRestart {}
    function Invoke-ModeChange { [void]$log.Add('EnableMode') }
    function Invoke-CheckedStage { [void]$log.Add('Stage') }
    function Read-Host($message) {
        if ($message -like '*Prepare the patch*' -or $message -like '*Turn on Test Mode*') { [void]$log.Add('Consent'); return $stageReply }
        if ($message -like 'Open Microsoft Windows SDK*') { [void]$log.Add('SDKConsent'); return $sdkReply }
        throw "Unexpected prompt: $message"
    }
    function Get-Command($Name,$CommandType,$ErrorAction) {
        if ($Name -ne 'New-SelfSignedCertificate') { throw "Unexpected cmdlet: $Name" }
        [void]$log.Add('PKI')
        return $hasPKI
    }
    function Get-SigningTool {
        [void]$log.Add('SignTool')
        if ($sdk.Installed) { return 'MockSignTool' }
    }
    function Find-WinGet {
        [void]$log.Add('Find')
        if ($hasWinGet) { return 'Invoke-MockWinGet' }
    }
    function Invoke-MockWinGet {
        [void]$log.Add('Install')
        'Simulated SDK installer output'
        $sdk.Installed = $installTool
        $script:LASTEXITCODE = $installerExit
    }
    $sdk=@{Installed=$false}
    $hasPKI=$true
    $hasWinGet=$true
    $stageReply='y'
    $sdkReply='y'
    foreach ($secureBoot in 0,1) {
        foreach ($mode in $false,$true) {
            $state.TestMode=$mode
            $ready=Test-BootReady $state $secureBoot
            Assert-Case ($ready -is [bool] -and $ready -eq ($mode -and !$secureBoot)) 'Scalar boot decision'
            $log.Clear()
            Start-Guide
            Assert-Case (($log -join ',') -eq 'Check,Status') 'CheckOnly skips prompts, boot lookup and prerequisites'
            $CheckOnly=$false
            $stageReply=''
            $log.Clear()
            Start-Guide
            $expected=if ($mode) {'Check,Status,Consent'} elseif ($secureBoot) {'Check,Status,Boot'} else {'Check,Status,Boot,Consent'}
            Assert-Case (($log -join ',') -eq $expected) 'Enter stops before prerequisites or changes'
            $stageReply='y'
            if (!$ready) {
                $log.Clear()
                Start-Guide
                $expected=if ($mode) {'Check,Status,Consent,Boot'} elseif ($secureBoot) {'Check,Status,Boot'} else {'Check,Status,Boot,Consent,EnableMode'}
                Assert-Case (($log -join ',') -eq $expected) 'Only explicit Test Mode consent can enable the setting'
            }
            $CheckOnly=$true
        }
    }
    $CheckOnly=$false
    $secureBoot=0
    $state.TestMode=$true
    $log.Clear()
    $hasPKI=$false
    Expect-Stop { Start-Guide } 'PKI cmdlets are missing'
    $hasPKI=$true
    $hasWinGet=$false
    Expect-Stop { Start-Guide } 'Install Windows SDK'
    $hasWinGet=$true
    $sdkReply=''
    Expect-Stop { Start-Guide } 'SDK setup declined'
    Assert-Case (!$sdk.Installed -and !($log -eq 'Stage')) 'No installation or changes on missing or declined tools'
    $sdkReply='y'
    $installTool=$false
    $installerExit=0
    Expect-Stop { Start-Guide } 'SignTool is unavailable'
    $installTool=$true
    $installerExit=1
    Expect-Stop { Start-Guide } 'SignTool is unavailable'
    Assert-Case (!($log -eq 'Stage')) 'No staging after unsuccessful SDK setup'
    $sdk.Installed=$false
    $installerExit=0
    $log.Clear()
    $guideText = @(Start-Guide 6>&1)
    $output = @($guideText | Where-Object { $_ -isnot [System.Management.Automation.InformationRecord] })
    $sdkMessage=$guideText | Out-String
    Assert-Case ($sdkMessage.Contains('clear the default selections') -and $sdkMessage.Contains('Select ONLY') -and $sdkMessage.Contains('Windows SDK Signing Tools for Desktop Apps')) 'Only the signing component is requested'
    Assert-Case ($output.Count -eq 0) 'Installer chatter stays on the console'
    Assert-Case (($log -join ',') -eq 'Check,Status,Consent,Boot,PKI,SignTool,Find,SDKConsent,Install,SignTool,Stage') 'SDK and staging require consent'
    $log.Clear()
    Start-Guide
    Assert-Case (($log -join ',') -eq 'Check,Status,Consent,Boot,PKI,SignTool,Stage') 'Installed SignTool skips installer lookup'
}
Test-SetupPrompts
function Confirm-SigningTools { [void]$log.Add('Prerequisites') }
$CheckOnly=$false
$reply='y'
$log.Clear()
$adminTest=$false
Expect-Stop {Start-Guide} 'Administrator approval'
$adminTest=$true
$ProtectedSession=$false
Expect-Stop {Start-Guide} 'Administrator approval'
$ProtectedSession=$true
Start-Guide
Assert-Case (($log -join ',') -eq 'Check,Status,Boot,Prerequisites,Stage,Status,ReloadTrial,Status') 'One guided pass through stage and verification'
$state.CandidateOK=$false
Expect-Stop { Confirm-AfterAction $sample Stage } 'cannot verify the new driver'
$state = New-Status $sample
$state.RestoreUtc = $state.LastBootUtc
$state.TrialIdentityOK=$true
$state.DeviceAndBindingOK=$false
Assert-Case ((Get-NextAction Record $state) -eq 'Restart') 'Restart before relying on stale failed binding'
$state.StockHashOK=$false
Expect-Stop { Get-NextAction Record $state } 'failed the checks'

# Simulate a complete boot, rollback and cleanup without touching any device.
$state = New-Status $sample
$saved = New-Snapshot $sample
$saved.Path = $stockBase+$sample.Trial
$saved.Record = @{profile=$sample.Profile;hash='A'*64;thumb='B'*40;unsignedTarget='C'*64;stageUtc=[datetime]::UtcNow;expires=[datetime]::UtcNow.AddYears(1);restoreUtc=$null;release='1.0.0'} | ConvertTo-Json
$state.Result = 'TRIAL CONSISTENT AFTER RESTART'
$state.Configured = $saved.Path
$state.StageUtc = [datetime]'2025-01-01'
$state.TrialIdentityOK=$true
$statusError=$false
$fallbackOK=$true
function Get-ServiceSnapshot($Rows) { $saved }
function Confirm-StockPath($Row) {
    [void]$log.Add('VerifyPath')
    if (!$fallbackOK) { throw 'Unknown original' }
}
function Invoke-Engine($Row, $Action) {
    [void]$log.Add($Action)
    switch ($Action) {
        Status { if ($statusError) { throw 'Damaged record' }; return $state }
        Restore {
            $saved.Path = $stockBase+$Row.Original
            $state.Configured = $saved.Path
            $state.RestoreUtc=$state.LastBootUtc
            $state.Result='STOCK CONFIGURED - VERIFY RESTART BEFORE CLEANUP'
        }
        Clean {
            $state.StageUtc=$state.RecordedHash=$null
            $saved.Record=$null
            $state.Result='STOCK CONFIGURED'
        }
    }
}
function Test-PatchRelaunch {
    $RestoreOnly=$CheckOnly=$false
    function Read-Host {throw 'Unexpected prompt on relaunch'}
    function Request-Administrator {throw 'Unexpected elevation on relaunch'}
    $state.ExpiryUtc=[datetime]::UtcNow.AddDays(29)
    $log.Clear()
    $report=Start-Guide 6>&1 | Out-String
    Assert-Case (($log -join ',') -eq 'Status' -and $report.Contains('INSTALLATION SUCCESSFUL') -and $report.Contains('restore.cmd') -and !$report.Contains('Restore before')) 'Verified installation is informational'
    $bootChoice='Off'
    function Get-LoaderMode { [pscustomobject]@{Mode=$bootChoice} }
    Expect-Stop {Start-Guide} 'Do not restart Windows'
    $bootChoice='On'
    Assert-Case ($report.Contains('Sudden loud noise can still occur.')) 'Restart success retains warning'
    $success=$state.Result
    $state.Result='TRIAL VERIFIED AFTER DEVICE RELOAD'
    $report=Start-Guide 6>&1 | Out-String
    Assert-Case ($report.Contains('Sudden loud noise can still occur.')) 'Reload success retains warning'
    Assert-Case ($report.Contains('INSTALLATION SUCCESSFUL')) 'Same-boot relaunch recognizes verified device reload'
    $state.Result='STAGED - RESTART REQUIRED'
    $bootChoice='Off'
    Expect-Stop {Start-Guide} 'Do not restart Windows'
    $bootChoice='On'
    $report=Start-Guide 6>&1 | Out-String
    Assert-Case ($report.Contains('Windows restart required') -and !$report.Contains('INSTALLATION SUCCESSFUL')) 'Staging requires a restart'
    $state.Result='CERTIFICATE EXPIRED - RESTORE BEFORE USE'
    Expect-Stop { Start-Guide } 'certificate expired'
    $state.Result=$success
    $statusError=$true
    Expect-Stop { Start-Guide } 'Installation could not be verified'
    $statusError=$false
    $RestoreOnly=$true
    function Invoke-Engine($Row,$Action) {
        [void]$log.Add($Action)
        if ($Action -eq 'Status') {return $state}
        throw 'Restore requested'
    }
    function Read-Host($question) { if ($question -like '*Restore the original driver?*') {return 'y'}; throw 'Unexpected question' }
    $log.Clear()
    Expect-Stop {Start-Guide} 'Restore requested'
    Assert-Case (($log -join ',') -eq 'Status,Restore') 'Restore launcher still offers recovery'
}
Test-PatchRelaunch
$RestoreOnly=$true
$log.Clear()
Start-Guide
Assert-Case (($log -join ',') -eq 'Status,Restore,Status,ReloadStock,Status,VerifyPath') 'Rollback verifies status'
$RestoreOnly=$false
$log.Clear()
Start-Guide
Assert-Case (($log -join ',') -eq 'Status') 'Patch launcher does not clean a restored record'
$RestoreOnly=$true
$log.Clear()
Start-Guide
Assert-Case (($log -join ',') -eq 'Status') 'Restore launcher waits until restart to clean'
$state.LastBootUtc=$state.RestoreUtc.AddMinutes(1)
$state.RecordedHash='A'*64
$state.Result='STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT'
$log.Clear()
Start-Guide
Assert-Case (($log -join ',') -eq 'Status,Status,Check,Clean,Status') 'Recheck original driver before automatic cleanup'
$statusError=$true
$log.Clear()
Confirm-AfterAction $sample Restore
Assert-Case (($log -join ',') -eq 'Status,VerifyPath') 'Confirm original independently after Status failure'
$fallbackOK=$false
Expect-Stop { Confirm-AfterAction $sample Restore } 'Unknown original'
Expect-Stop { Confirm-AfterAction $sample Stage } 'Damaged record'
$saved.Path=$stockBase+$sample.Trial
$CheckOnly=$true
Expect-Stop { Start-Guide } 'Setup cannot verify the patched driver'
$statusError=$false
$state.Result='INCOMPLETE OR INCONSISTENT - DO NOT USE'
Expect-Stop { Start-Guide } 'Setup cannot verify the patched driver'
$CheckOnly=$false
$RestoreOnly=$true
$state=New-Status $sample
$saved=New-Snapshot $sample
$state.TestMode=$false
$log.Clear()
Start-Guide
Assert-Case ($log.Count -eq 0) 'Restore never enables Test Mode or stages'
$fallbackOK=$true
function Test-BootValues {
    function Get-ItemProperty {
        if ($item -eq 'missing') { throw 'missing' }
        if ($item -eq 'empty') {return @{}}
        return @{UEFISecureBootEnabled=$item}
    }
    foreach ($item in 'missing','empty',2,'0') {Expect-Stop {Get-SecureBootFlag} 'cannot check Secure Boot'}
    foreach ($item in 0,1) {Assert-Case ((Get-SecureBootFlag) -eq $item) 'Valid boot flag'}
}
Test-BootValues
function Get-SecureBootFlag { return $secureBoot }
$mock=@{Record=$null; Loader='first'; Mode='On'; Writes=0}
function Get-LoaderMode { [pscustomobject]@{Loader=$mock.Loader;Mode=$mock.Mode} }
function Read-ModeRecord { $mock.Record }
function Save-ModeRecord($Record) { $mock.Record=$Record }
function Set-LoaderMode($Entry,$Mode) {
    if (!$mock.Record) {throw 'Missing recovery data'}
    $mock.Mode=$Mode
    $mock.Writes++
}
Update-ModeSetting $sample $true
Assert-Case (!$mock.Record -and !$mock.Writes) 'Preexisting On left untouched'
Expect-Stop { Update-ModeSetting $sample $false } 'No matching'
foreach ($before in 'Off','Absent') {
    $mock.Mode=$before
    Update-ModeSetting $sample $true
    Assert-Case ($mock.Mode -eq 'On' -and $mock.Record.Before -eq $before) 'Saved previous value'
    $mock.Loader='second'
    Expect-Stop { Update-ModeSetting $sample $false } 'No matching'
    $mock.Loader='first'
    $reply=''
    Offer-ModeRestore $sample
    Assert-Case ($mock.Mode -eq 'On' -and $mock.Record) 'Enter keeps Test Mode'
    Update-ModeSetting $sample $false
    Assert-Case ($mock.Mode -eq $before -and !$mock.Record) 'Exact boot restoration'
}
$secureBoot=1
Expect-Stop { Update-ModeSetting $sample $true } 'state changed'
$secureBoot=0
$RestoreOnly=$false
$reply=''
$log.Clear()
Start-Guide
Assert-Case (($log -join ',') -eq 'Check,Status') 'Elevated refusal performs no change'
$reply='y'
Expect-Stop { Start-Guide } 'Unexpected administrator action'
$RestoreOnly=$true
$mock.Record=[pscustomobject]@{Profile=$sample.Profile;Before='Off';Loader='first'}
$mock.Mode='On'
$reply=''
Start-Guide
Assert-Case ($mock.Record -and $mock.Mode -eq 'On') 'Undo confirmation required after elevation'
$reply='y'
function Test-ConfirmedUndo {
    function Invoke-ModeChange($Row,$Enable) { if (!$Enable) { $log.Add('UndoMode') } }
    $log.Clear()
    Start-Guide
    Assert-Case (($log -join ',') -eq 'UndoMode') 'Restore runs the approved undo in the same session'
}
Test-ConfirmedUndo
$RestoreOnly=$false
function Test-InterruptedChange {
    $mock.Loader='first'
    foreach ($before in 'Off','Absent') {
        foreach ($now in 'Absent','Off','On') {
            $mock.Record=[pscustomobject]@{Profile=$sample.Profile;Loader='first';Before=$before;Confirmed=$true}
            $mock.Mode=$now
            $report=(Update-ModeSetting $sample $false 6>&1 | Out-String)
            Assert-Case (($report -match 'Power > Restart') -eq ($now -eq 'On')) 'Only changed settings request restart'
            Assert-Case (!$mock.Record -and $mock.Mode -ne 'On') 'Independent off state does not block recovery'
        }
    }
    $mock.Record=[pscustomobject]@{Profile=$sample.Profile;Loader='old';Before='Off'}
    $reply='RETIRE'
    $mock.Mode='On'
    $report=(Update-ModeSetting $sample $false 6>&1 | Out-String)
    Assert-Case ($report -notmatch 'Power > Restart') 'No restart after RETIRE'
    Assert-Case (!$mock.Record -and $mock.Mode -eq 'On') 'Retiring record never edits a different loader'
    $mock.Record=[pscustomobject]@{Profile=$sample.Profile;Loader='first';Before='Off';Confirmed=$false}
    $reply='y'
    Expect-Stop {Update-ModeSetting $sample $false} 'Unconfirmed'
    $reply='UNDO'
    function Get-ServiceSnapshot { $testService }
    $testService=@()
    Update-ModeSetting $sample $false
    Assert-Case (!$mock.Record -and $mock.Mode -eq 'Off') 'Undo with removed service and no device'
    $testService=New-Snapshot $profiles[0]
    Confirm-NoTrial
    $testService.Path=$stockBase+$sample.Trial
    Expect-Stop {Confirm-NoTrial} 'original driver first'
    $testService.Path='unrecognized'
    Expect-Stop {Confirm-NoTrial} 'original driver first'
}
Test-InterruptedChange
function Test-StageFailure {
    $stage=@{Path='stock';Mode='On';Recovered=$false}
    function Get-LoaderMode { [pscustomobject]@{Loader='first';Mode=$stage.Mode} }
    function Confirm-StockPath { if ($stage.Path -ne 'stock') {throw 'unknown path'} }
    function Get-ServiceSnapshot { [pscustomobject]@{Path=$stockBase+$sample.Trial} }
    function Invoke-Engine($Row,$Action) {
        if ($Action -eq 'Restore') { $stage.Path='stock';$stage.Recovered=$true;return }
        if ($Action -eq 'Stage') {
            $stage.Path='trial'
            if ($failWrite) {throw 'readback failed'}
            $stage.Mode='Off'
            return
        }
        $report=New-Status $sample
        $report.TrialIdentityOK=$report.TrialHashOK=$report.CandidateOK=$true
        $report.Configured=$stockBase+$sample.Trial
        $report.Result='STAGED - RESTART REQUIRED'
        return $report
    }
    foreach ($failWrite in $false,$true) {
        $stage.Mode='On';$stage.Recovered=$false
        Expect-Stop {Invoke-CheckedStage $sample first} 'Original driver selected'
        Assert-Case ($stage.Recovered -and $stage.Path -eq 'stock') 'Rollback after redirect and next-boot mismatch'
    }
    function Offer-ModeRestore {throw 'BCD unavailable'}
    function Confirm-NoTrial {}
    Assert-Case (!(Complete-ModeRecovery)) 'Boot failure separated from driver result'
}
Test-StageFailure
function Test-Encryption {
    function Get-CimInstance { [pscustomobject]@{ProtectionStatus=$value} }
    foreach ($value in 0,1,2) {
        Assert-Case ((Get-EncryptionStatus) -eq @('Off or suspended','On','Unknown')[$value]) 'Encryption status'
        $screen=Show-ModeWarning 6>&1 | Out-String
        $label=@('is off or suspended','protection is on','cannot check BitLocker')[$value]
        Assert-Case ($screen.Contains($label) -and $screen.Contains('48-digit') -and $screen.Contains('Do not type your key')) 'Protection-specific recovery instructions'
        Assert-Case ($screen.Contains('entire PC') -and $screen.Contains('does not install the patch')) 'Separate boot change'
        Assert-Case (!(($screen -split '\r?\n') | Where-Object Length -gt 72)) 'Test Mode fits a narrow window'
    }
}
Test-Encryption
$cmd=Get-BootstrapCommand "C:\folder with ' quotes" (('A'*64)+','+(Confirm-Inputs -ReturnPins)) Restore
[void][scriptblock]::Create($cmd)
Assert-Case (!$cmd.Contains('folder with') -and $cmd.Contains('Package changed during elevation')) 'Bootstrap has fixed validation and path as data'
Expect-Stop { Get-BootstrapCommand 'x' 'wrong' Restore } 'Invalid elevation request'
# Exercise the bootstrap's copy checks without elevation, ACL edits or executable payloads.
function Test-ProtectedCopy {
    $oldModules=$env:PSModulePath
    $temp=[IO.Directory]::CreateTempSubdirectory('XonarCopyTest-').FullName
    $files='Start.ps1','Xonar.ps1','profiles.csv'
    try {
        foreach ($name in $files) { [IO.File]::WriteAllText((Join-Path $temp $name),"original $name") }
        $pins=($files | ForEach-Object { (Get-FileHash -LiteralPath (Join-Path $temp $_)).Hash }) -join ','
        $src=Get-BootstrapCommand $temp $pins Restore
        $prefix=$src.Substring(0,$src.IndexOf('        $base='))
        $tail=$src.Substring($src.IndexOf('        for ($i=0;'))
        $beforeRun=$tail.Substring(0,$tail.IndexOf('        & ('))
        $cleanup=$tail.Substring($tail.IndexOf('    } catch {'))
        $sim=$prefix+'        $dir=[IO.Directory]::CreateTempSubdirectory("XonarDestination-").FullName'+[Environment]::NewLine+$beforeRun+'
        [IO.File]::WriteAllText((Join-Path $src $changed),"changed after check")
        $result=[IO.File]::ReadAllText((Join-Path $dir $changed))
'+$cleanup.Replace('exit $result','return $result')
        $run=[scriptblock]::Create($sim)
        foreach ($changed in $files) {
            $result=& $run
            Assert-Case ($result -eq "original $changed") 'Source changes after verification cannot change protected bytes'
            $result=& $run
            Assert-Case ($result -eq 1) 'Changed source during UAC rejected'
            [IO.File]::WriteAllText((Join-Path $temp $changed),"original $changed")
        }
    } finally {
        $env:PSModulePath=$oldModules
        foreach ($name in $files) { [IO.File]::Delete((Join-Path $temp $name)) }
        [IO.Directory]::Delete($temp,$false)
    }
}
Test-ProtectedCopy
function Test-Session {
    $events=[Collections.Generic.List[string]]::new()
    function Test-Administrator {return $admin}
    function Request-Administrator($Recovery) {
        $events.Add("launch-$Recovery")
        if ($cancel) {throw 'UAC declined'}
    }
    function Start-Guide { $events.Add("guide-$RestoreOnly") }
    $entry=[scriptblock]::Create(($source -split '# Launcher entry')[1].Replace('exit $code','return $code'))
    foreach ($RestoreOnly in $true,$false) {
        $CheckOnly=$ProtectedSession=$admin=$cancel=$false
        $events.Clear()
        $result=& $entry
        Assert-Case ($result -eq 30 -and ($events -join ',') -eq "launch-$RestoreOnly") 'Launcher hands off without starting its own guide'
        $ProtectedSession=$admin=$true
        $screen=@(& $entry 6>&1)
        Assert-Case ($screen[-1] -eq 0 -and ($events -join ',') -eq "launch-$RestoreOnly,guide-$RestoreOnly") 'Only the protected session displays setup'
        $events.Clear()
        $ProtectedSession=$admin=$false
        $cancel=$true
        $screen=@(& $entry 6>&1)
        Assert-Case ($screen[-1] -eq 1 -and ($events -join ',') -eq "launch-$RestoreOnly") 'Declined UAC never starts the guide or fallback'
        $admin=$true
        $events.Clear()
        $screen=@(& $entry 6>&1)
        Assert-Case ($screen[-1] -eq 1 -and !$events.Count) 'Already elevated source never runs a guide from the download folder'
        $CheckOnly=$true
        $admin=$false
        $result=& $entry
        Assert-Case ($result -eq 0 -and ($events -join ',') -eq "guide-$RestoreOnly") 'CheckOnly remains read only without elevation'
    }
}
Test-Session
function Test-CancelFailure {
    $CheckOnly=$false
    $ProtectedSession=$RestoreOnly=$true
    $saved=New-Snapshot $sample
    $saved.Record=@{profile=$sample.Profile;preparing=$true;hash='A'*64;thumb='B'*40;unsignedTarget='C'*64;stageUtc=[datetime]::UtcNow;expires=[datetime]::UtcNow.AddYears(1);restoreUtc=$null;release='1.0.0'} | ConvertTo-Json
    function Get-ServiceSnapshot { $saved }
    function Invoke-Engine { throw 'Simulated interrupted signing cleanup' }
    function Read-ModeRecord { [pscustomobject]@{Profile=$sample.Profile} }
    function Read-Host($question) {
        if ($question -like '*Cancel preparation*') {return 'y'}
        $log.Add('UndoPrompt')
        return ''
    }
    $log.Clear()
    $entry=[scriptblock]::Create(($source -split '# Launcher entry')[1].Replace('exit $code','return $code'))
    $result=& $entry 6>$null
    Assert-Case ($result -eq 1 -and ($log -join ',') -eq 'UndoPrompt') 'Failed cancellation offers Test Mode undo once'
}
Test-CancelFailure
function Test-Declines {
    function Get-LoaderMode { [pscustomobject]@{Loader='first';Mode='On'} }
    function Confirm-StockPath {}
    function Get-ServiceSnapshot { New-Snapshot $sample }
    function Invoke-Engine {throw 'Refused: cancelled'}
    $message=(Invoke-CheckedStage $sample first 6>&1 | Out-String)
    Assert-Case ($message.Contains('Cancelled. No driver changes') -and $message -notmatch 'Restart|restore.cmd') 'Stage decline is not a failed installation'
}
Test-Declines
function Test-RestartScreen {
    $CheckOnly=$RestoreOnly=$false
    $state=New-Status $sample
    $state.TestMode=$false
    $reply='y'
    function Test-Administrator {return $true}
    function Get-SecureBootFlag {return $secure}
    function Invoke-ModeChange {if ($failure) {throw 'simulated refusal'}}
    function Clear-Host {Write-Host 'CLEARED'}
    $entry=[scriptblock]::Create(($source -split '# Launcher entry')[1].Replace('exit $code','return $code'))
    foreach ($scenario in 'verified','decline','blocked','failed') {
        $failure=$scenario -eq 'failed'
        $secure=[int]($scenario -eq 'blocked')
        $reply=if($scenario -eq 'decline'){''}else{'y'}
        $lines=@(& $entry 6>&1)
        $exitCode=$lines[-1]
        $screen=$lines | Out-String
        if ($scenario -eq 'verified') {
            Assert-Case ($exitCode -eq 0 -and $screen.Contains('CLEARED')) 'Verified setup clears the console'
            Assert-Case ($screen -match '(?s)CLEARED.*RESTART WINDOWS.*PATCH IS NOT INSTALLED YET.*Power > Restart.*Sign back in.*run-patch.cmd AGAIN') 'Restart screen shows required steps in order'
        } else {
            Assert-Case (!$screen.Contains('CLEARED') -and !$screen.Contains('RESTART WINDOWS TO CONTINUE')) 'No restart screen for blocked, failed or cancelled changes'
        }
    }
}
Test-RestartScreen
function Test-Reinstall($sample,$scenario) {
    $CheckOnly=$RestoreOnly=$false
    $ProtectedSession=$true
    $saved=New-Snapshot $sample
    $saved.Record=@{profile=$sample.Profile;hash='A'*64;thumb='B'*40;unsignedTarget='C'*64;stageUtc=[datetime]::UtcNow;expires=[datetime]::UtcNow.AddYears(1);restoreUtc=$null;release='1.0.0'} | ConvertTo-Json
    $saved.Files=@($sample.Profile)
    $state=New-Status $sample
    $state.Result='STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT'
    $state.RestoreUtc=$state.LastBootUtc.AddMinutes(-2)
    $state.TrialIdentityOK=$true
    $state.RecordedHash=$state.SignedHash='A'*64
    $state.RecordedRelease='0.3.0-rc14'
    $state.TestMode=$scenario -notin 'modeOff','declineMode','secureBoot'
    $secureBoot=[int]($scenario -eq 'secureBoot')
    if ($scenario -eq 'mismatch') { $state.SignedHash='B'*64 }
    if ($scenario -eq 'missingRestore') { $state.RestoreUtc=$null }
    if ($scenario -eq 'unhealthy') { $state.DeviceAndBindingOK=$false }
    if ($scenario -eq 'beforeRestart') { $state.RestoreUtc=$state.LastBootUtc }
    if ($scenario -eq 'noFile') { $state.SignedHash=$null; $saved.Files=@(); $state.Result='STOCK CONFIGURED' }
    $log.Clear()
    function Get-ServiceSnapshot { $saved }
    function Get-StockChoices {
        $log.Add('Detect')
        if ($scenario -ne 'changedCard') {return $sample}
    }
    function Request-Administrator {throw 'Unexpected second elevation'}
    function Complete-ModeRecovery {throw 'Unexpected Test Mode undo'}
    function Show-TestModeRestart {}
    function Read-ModeRecord {return $null}
    function Get-LoaderMode { [pscustomobject]@{Loader='first';Mode='On'} }
    function Invoke-ModeChange($Row,$Enable) {
        if (!$Enable) {throw 'Unexpected undo'}
        $log.Add('Enable')
    }
    function Invoke-CheckedStage($Row,$Loader) {
        if ($Row.Profile -ne $sample.Profile) {throw 'Profile changed'}
        $log.Add('Stage')
    }
    function Read-Host($message) {
        if ($message -like '*Finish cleanup and continue*') {
            $log.Add('AskCleanup')
            if ($scenario -eq 'decline') {return ''}
            if ($scenario -eq 'recordChanged') { $saved.Record=$null; $saved.Files=@() }
            return 'y'
        }
        if ($message -like '*Turn on Test Mode*') {$log.Add('AskMode');if ($scenario -eq 'declineMode') {return ''};return 'y'}
        if ($message -like '*Prepare the patch*') {
            $log.Add('AskPatch')
            if ($scenario -eq 'declinePatch') {return ''}
            return 'y'
        }
        throw "Unexpected prompt $message"
    }
    function Invoke-Engine($Row,$Action) {
        $log.Add($Action)
        switch ($Action) {
            Status {return $state.PSObject.Copy()}
            Check {return}
            Clean {
                if ($scenario -eq 'failed') {throw 'Cleanup failed'}
                if ($scenario -eq 'stale') {return}
                $state.RecordedHash=$state.SignedHash=$state.RecordedRelease=$state.RestoreUtc=$null
                $state.TrialIdentityOK=$false
                $saved.Files=@()
                $saved.Record=$null
                $state.Result='STOCK CONFIGURED'
            }
            default {throw "Unexpected engine action $Action"}
        }
    }
    $blocked=@{mismatch='Unexpected leftover';missingRestore='completed restore';unhealthy='failed the checks';recordChanged='installation changed';failed='Cleanup failed';stale='Cleanup could not be verified';changedCard='no longer matches'}
    if ($blocked.ContainsKey($scenario)) {
        Expect-Stop {Start-Guide} $blocked[$scenario]
        Assert-Case (!($log -contains 'AskPatch') -and !($log -contains 'Stage')) "Blocked reinstall $scenario"
        if ($scenario -in 'mismatch','missingRestore','unhealthy','recordChanged') {Assert-Case (!($log -contains 'Clean')) 'Blocked before cleanup'}
        return
    }
    $screen=Start-Guide 6>&1 | Out-String
    if ($scenario -in 'declinePatch','declineMode','secureBoot') {
        Assert-Case ($screen.Contains('Cleanup complete. Patch not installed.')) 'Describe completed cleanup after installation stops'
    }
    $prefix='Status,Check,AskCleanup,Status,Check,Clean,Status,Detect,Check,Status'
    $expected=switch ($scenario) {
        beforeRestart {'Status'}
        decline {'Status,Check,AskCleanup'}
        declinePatch {"$prefix,AskPatch"}
        declineMode {"$prefix,AskMode"}
        secureBoot {$prefix}
        modeOff {"$prefix,AskMode,Enable"}
        default {"$prefix,AskPatch,Prerequisites,Stage"}
    }
    Assert-Case (($log -join ',') -eq $expected) "Reinstall $scenario $($sample.Profile) sequence $($log -join ',')"
}
foreach ($profileRow in $profiles) { Test-Reinstall $profileRow 'ready' }
foreach ($scenario in 'noFile','decline','declinePatch','modeOff','declineMode','secureBoot','beforeRestart','mismatch','missingRestore','unhealthy','recordChanged','failed','stale','changedCard') {
    Test-Reinstall $profiles[1] $scenario
}
function Test-ImmediateRestore($sample,$scenario) {
    $CheckOnly=$false
    $RestoreOnly=$ProtectedSession=$true
    $saved=New-Snapshot $sample
    $saved.Record=@{profile=$sample.Profile;hash='A'*64;thumb='B'*40;unsignedTarget='C'*64;stageUtc=[datetime]::UtcNow;expires=[datetime]::UtcNow.AddYears(1);restoreUtc=$null;release='1.0.0'} | ConvertTo-Json
    $saved.Path=$stockBase+$sample.Trial
    $saved.Files=@($sample.Profile)
    $state=New-Status $sample
    $state.Configured=$saved.Path
    $state.Result='TRIAL VERIFIED AFTER DEVICE RELOAD'
    $state.TrialIdentityOK=$true
    $state.RecordedHash=$state.SignedHash='A'*64
    $state.RecordedRelease='0.3.0-rc16'
    $state | Add-Member -NotePropertyName LiveVerified -NotePropertyValue $true
    if ($scenario -eq 'afterBoot') {
        $state.Configured=$saved.Path=$stockBase+$sample.Original
        $state.RestoreUtc=$state.LastBootUtc.AddMinutes(-1)
        $state.LiveVerified=$false
        $state.Result='STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT'
    }
    $log.Clear()
    function Test-Administrator {return $true}
    function Get-ServiceSnapshot {
        if ($scenario -eq 'changed' -and $log.Contains('ReloadStock')) {$state.LiveVerified=$false}
        return $saved
    }
    function Get-StockChoices {return $sample}
    function Read-ModeRecord {return $null}
    function Confirm-StockPath { $log.Add('VerifyPath') }
    function Read-Host($question) {
        if ($question -like '*Restore the original driver?*') {
            $log.Add('RestorePrompt')
            if ($scenario -eq 'refuse') {return ''}
            return 'y'
        }
        throw "Unexpected question $question"
    }
    function Invoke-Engine($Row,$Action) {
        $log.Add($Action)
        switch ($Action) {
            Status {return $state.PSObject.Copy()}
            Restore {
                $state.Configured=$saved.Path=$stockBase+$Row.Original
                $state.RestoreUtc=$state.LastBootUtc
                $state.LiveVerified=$false
                $state.Result='STOCK CONFIGURED - VERIFY RESTART BEFORE CLEANUP / TRIAL LEFTOVERS PRESENT'
            }
            ReloadStock {
                if ($scenario -eq 'busy') {throw 'Device busy'}
                $state.LiveVerified=$true
                $state.Result='STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT'
            }
            Check {return}
            Clean {
                $state.RecordedHash=$state.SignedHash=$state.RecordedRelease=$state.RestoreUtc=$null
                $state.TrialIdentityOK=$state.LiveVerified=$false
                $state.Result='STOCK CONFIGURED'
                $saved.Record=$null
                $saved.Files=@()
            }
            default {throw "Unexpected action $Action"}
        }
    }
    if ($scenario -eq 'changed') {
        Expect-Stop {Start-Guide} 'Restore status changed'
        Assert-Case (!($log -contains 'Clean')) 'Changed proof blocks cleanup'
        return
    }
    $screen=Start-Guide 6>&1 | Out-String
    Assert-Case (($screen.Contains('Windows restart required')) -eq ($scenario -eq 'busy')) 'Restore restart instructions'
    Assert-Case (($log -contains 'RestorePrompt') -eq ($scenario -ne 'afterBoot')) 'No cleanup prompt on return'
    Assert-Case (($log -contains 'Restore') -eq ($scenario -in 'ready','busy')) 'Restore requires initial consent'
    Assert-Case (($log -contains 'Clean') -eq ($scenario -in 'ready','afterBoot')) 'Verified restore cleans automatically'
    Assert-Case ($screen.Contains('Cleanup complete.') -eq ($scenario -in 'ready','afterBoot')) 'Clear cleanup result'
}
foreach ($r in $profiles) {Test-ImmediateRestore $r ready;Test-ImmediateRestore $r afterBoot}
foreach ($scenario in 'refuse','busy','changed') {Test-ImmediateRestore $profiles[1] $scenario}
function Test-StageFallback {
    function Get-LoaderMode { [pscustomobject]@{Loader='mock';Mode='On'} }
    $state=New-Status $sample
    $state.ExpiryUtc=[datetime]::UtcNow.AddYears(1)
    function Invoke-Engine($Row,$Action) {
        if ($Action -eq 'Stage') {
            $state.Configured=$stockBase+$Row.Trial
            $state.Result='STAGED - RESTART REQUIRED'
            $state.TrialIdentityOK=$state.TrialHashOK=$state.CandidateOK=$true
        } elseif ($Action -eq 'ReloadTrial') {
            if ($retryFault) {$retryFault.active=$true}
            if ($tamper) {$state.TrialHashOK=$false}
            throw 'Device busy'
        } elseif ($Action -eq 'Status') {
            if ($retryFault -and $retryFault.active -and $retryFault.kind -eq 'status') {throw 'Status unavailable'}
            return $state
        }
        elseif ($Action -eq 'Restore') {$state.Configured=$stockBase+$Row.Original}
        else {throw "Unexpected action $Action"}
    }
    function Confirm-StockPath {}
    $retryFault=$null
    $tamper=$false
    $screen=Invoke-CheckedStage $sample mock 6>&1 3>&1 | Out-String
    Assert-Case ($screen.Contains('Windows restart required') -and !$screen.Contains('INSTALLATION SUCCESSFUL')) 'Busy device fallback'
    foreach ($problem in '10','39','52','14','0') {
        $state.DeviceProblemCodes=$problem
        $state.DeviceAndBindingOK=$false
        $state.ServiceState='Stopped'
        $screen=Invoke-CheckedStage $sample mock 6>&1 | Out-String
        Assert-Case (($state.Configured -eq ($stockBase+$sample.Original)) -eq ($problem -ne '14')) "Fallback for problem $problem"
        Assert-Case ($screen.Contains('finish cleanup') -eq ($problem -ne '14')) 'Specific restart destination'
    }
    $tamper=$true
    Expect-Stop {Invoke-CheckedStage $sample mock} 'Configuration changed'
    Assert-Case ($state.Configured -eq ($stockBase+$sample.Original)) 'Changed files restore the original path'
    $tamper=$false
    $retryFault=@{active=$false;kind=''}
    function Get-LoaderMode {
        if ($retryFault.active -and $retryFault.kind -eq 'loader') {throw 'Loader unavailable'}
        [pscustomobject]@{Loader='mock';Mode='On'}
    }
    foreach ($fault in 'loader','status') {
        $retryFault.active=$false
        $retryFault.kind=$fault
        Expect-Stop {Invoke-CheckedStage $sample mock} 'Setup selected the original driver'
        Assert-Case ($state.Configured -eq ($stockBase+$sample.Original)) 'Unknown fallback state restores original path'
    }
}
Test-StageFallback
function Test-RecoveryEntry {
    $CheckOnly=$false
    $ProtectedSession=$RestoreOnly=$true
    $state=New-Status $sample
    $state.Result='DRIVER INVENTORY UNAVAILABLE / TRIAL LEFTOVERS PRESENT'
    $state.ImageState='Unavailable'
    Expect-Stop {Get-NextAction Record $state} 'cannot list the drivers'
    function Start-Guide { Get-NextAction Record $state }
    function Confirm-Inputs {}
    function Read-ModeRecord {return @{Profile='ASUS_STXII'}}
    function Confirm-NoTrial {$log.Add('CheckStock')}
    function Offer-ModeRestore {$log.Add('Offer')}
    $log.Clear()
    $entry=[scriptblock]::Create(($source -split '# Launcher entry')[1].Replace('exit $code','return $code'))
    $result=& $entry 6>$null
    Assert-Case ($result -eq 1 -and ($log -join ',') -eq 'CheckStock,Offer') 'Independent Test Mode recovery on status failure'
    function Confirm-NoTrial {throw 'Unknown service path'}
    $log.Clear()
    $result=& $entry 6>$null
    Assert-Case ($result -eq 2 -and !$log.Count) 'No mode change for unknown path'
}
Test-RecoveryEntry
function Test-ReloadResults {
    function Invoke-Engine($Row,$Action) {
        if ($fail) {throw 'Simulated PnP refusal'}
        if ($Action -eq 'Status') {return $state}
    }
    $state=New-Status $sample
    $state.TrialIdentityOK=$true
    $state.RestoreUtc=$state.LastBootUtc
    $state | Add-Member -NotePropertyName LiveVerified -NotePropertyValue $true
    $fail=$false
    Assert-Case (Invoke-GuidedReload $sample ReloadStock) 'Verified stock reload allows cleanup'
    $state.LiveVerified=$false
    Assert-Case ((Get-NextAction Record $state) -eq 'Restart') 'Lost proof blocks cleanup'
    foreach ($fail in $true,$false) {
        foreach ($action in 'ReloadStock','ReloadTrial') {
            Assert-Case (!(Invoke-GuidedReload $sample $action)) 'Reload error or missing proof requires reboot'
        }
    }
}
Test-ReloadResults
function Test-ExceptionalRestore {
    $CheckOnly=$false
    $RestoreOnly=$ProtectedSession=$true
    $saved=New-Snapshot $sample
    $saved.Record='{'
    $saved.Files=@($sample.Profile)
    $state=New-Status $sample
    $log.Clear()
    function Get-ServiceSnapshot {return $saved}
    function Test-Administrator {return $true}
    function Read-ModeRecord {return $null}
    function Invoke-Engine($Row,$Action) {
        $log.Add($Action)
        switch ($Action) {
            RepairRecord {$saved.Record=$null;$saved.Files=@()}
            Status {return $state}
            default {throw 'Unexpected operation'}
        }
    }
    $CheckOnly=$true
    Expect-Stop {Start-Guide} 'record is damaged'
    $CheckOnly=$false
    $RestoreOnly=$false
    Expect-Stop {Start-Guide} 'record is damaged'
    $RestoreOnly=$true
    $msg=Start-Guide 6>&1 | Out-String
    Assert-Case (($log -join ',') -eq 'RepairRecord,Status' -and $msg.Contains('Cleanup complete')) 'Verified repair workflow'
    function Get-StockChoices {return $sample}
    $saved.Record='{}'
    $log.Clear()
    $msg=Start-Guide 6>&1 | Out-String
    Assert-Case (($log -join ',') -eq 'RepairRecord,Status' -and $msg.Contains('Cleanup complete')) 'Record-only repair workflow'
}
function Test-RestartLimit {
    $script:unreadableRecord=$false
    function Invoke-Engine($Row,$Action) {
        $log.Add($Action)
        if($Action -like 'Reload*'){throw [TimeoutException]::new('restart timeout')}
    }
    function Confirm-AfterAction {}
    function Get-LoaderMode {[pscustomobject]@{Mode='On';Loader='mock'}}
    function Confirm-StockPath {}
    foreach($install in $true,$false){
        $log.Clear()
        $script:restartTimedOut=$false
        if($install){Expect-Stop {Invoke-CheckedStage $sample mock} 'restart timeout'}
        else {Expect-Stop {Invoke-GuidedRestore $sample} 'restart timeout'}
        $expected=if($install){'Stage,ReloadTrial'}else{'Restore,ReloadStock'}
        Assert-Case (($log -join ',') -eq $expected -and $script:restartTimedOut) 'No device query or cleanup after timeout'
    }
}
Test-ExceptionalRestore
Test-RestartLimit
Write-Host "PASS $script:checks offline guided checks"
