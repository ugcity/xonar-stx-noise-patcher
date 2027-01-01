#requires -Version 7.4
# Guided front end for the Xonar patcher. Driver writes use the engine. Boot changes require separate approval.
[CmdletBinding()]
param(
    [switch]$ProtectedSession,
    [string]$StartPin,
    [switch]$CheckOnly,
    [switch]$RestoreOnly
)
if ($ProtectedSession) { $env:PSModulePath=[IO.Path]::Combine($PSHOME,'Modules')+';'+[IO.Path]::Combine([Environment]::SystemDirectory,'WindowsPowerShell\v1.0\Modules') }
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$engine = Join-Path $PSScriptRoot 'Xonar.ps1'
$manifest = Join-Path $PSScriptRoot 'profiles.csv'
$stockBase = '\SystemRoot\system32\drivers\'

function Confirm-Inputs([switch]$ReturnPins) {
    $items=@(
        @{Path=$engine; SHA='26AACE3A0AA77A6C00F4730095FE94259ABC0CEE0841F62C9511B9B692F14C73'}
        @{Path=$manifest; SHA='DFFAE98DAA6CB880E0898F2EFB0BAFF2DD908A0DE36E3738FEC30B6FD8906F92'}
    )
    foreach ($item in $items) {
        $file = Get-Item -LiteralPath $item.Path -Force
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint -or
            (Get-FileHash -LiteralPath $item.Path -Algorithm SHA256).Hash -ne $item.SHA) {
            throw "Unexpected $($file.Name). Extract a fresh, trusted package."
        }
    }
    if ($ReturnPins) { return $items.SHA -join ',' }
}
function Invoke-Engine($Row, $Action) {
    Confirm-Inputs
    if ($Action -notin 'Check','Status') {$script:changeStarted=$true}
    $pkg,$card = $Row.Profile.Split('_')
    & $engine -Package $pkg -Card $card -Action $Action
}

function Get-ServiceSnapshot($Rows) {
    $drivers = Join-Path ([Environment]::SystemDirectory) 'drivers'
    foreach ($name in ($Rows.Service | Sort-Object -Unique)) {
        $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SYSTEM\CurrentControlSet\Services\$name",$false)
        if (!$key) { continue }
        try {
            $path = $key.GetValue('ImagePath',$null,'DoNotExpandEnvironmentNames')
            if (!$path -or $key.GetValueKind('ImagePath') -ne 'ExpandString') { throw "Unexpected $name ImagePath." }
            $files = @(foreach ($r in $Rows) {
                if ($r.Service -ne $name) { continue }
                foreach ($suffix in @('', '.pending.sys')) {
                    if (Test-Path -LiteralPath (Join-Path $drivers ($r.Trial+$suffix))) { $r.Profile }
                }
            })
            [pscustomobject]@{ Name=$name; Path=$path; Record=$key.GetValue('XonarTrial03')
                Legacy=($null -ne $key.GetValue('STX1msTrialSHA256')); Files=$files }
        } finally { $key.Dispose() }
    }
}

# Prefer an exact recorded trial over a new device lookup. This also allows
# rollback when the device failed to start and Windows cannot report its status.
function Test-RecordShape($record) {
    if (!$record -or $record -is [array]) {return $false}
    foreach ($field in 'profile','hash','thumb','release','unsignedTarget','stageUtc','expires','restoreUtc') {
        if (!$record.PSObject.Properties[$field]) {return $false}
    }
    if ($record.profile -isnot [string] -or !$record.profile -or $record.release -isnot [string] -or
        $record.release -notmatch '\A(?:1\.0\.0|0\.3\.0-rc[0-9]+)\z' -or $record.hash -isnot [string] -or
        $record.hash -notmatch '^[0-9a-f]{64}$' -or $record.unsignedTarget -isnot [string] -or
        $record.unsignedTarget -notmatch '^[0-9a-f]{64}$' -or $record.thumb -isnot [string] -or
        $record.thumb -notmatch '^[0-9a-f]{40}$') {return $false}
    foreach ($field in 'stageUtc','expires','restoreUtc','restartTimeoutUtc') {
        if ($field -eq 'restartTimeoutUtc' -and !$record.PSObject.Properties[$field]) {continue}
        $value=$record.$field
        if ($field -eq 'restoreUtc' -and $null -eq $value) {continue}
        if ($value -is [datetime]) {continue}
        if ($value -isnot [string] -or $value -notmatch '^\d{4}-\d\d-\d\dT.+Z$') {return $false}
        try {[void][datetime]$value} catch {return $false}
    }
    return $true
}
function Find-ExistingTrial($Rows, $Services) {
    $found = @()
    foreach ($svc in $Services) {
        $known = @($Rows | Where-Object Service -eq $svc.Name)
        $alt = @($known | Where-Object { $svc.Path -eq ($stockBase+$_.Trial) })
        if ($alt.Count -eq 1) {
            $found += [pscustomobject]@{Row=$alt[0]; Phase='Trial'}
            continue
        }
        if ($svc.Legacy) { throw 'An earlier patch exists. Use its own recovery guide first.' }
        if (!($known | Where-Object { $svc.Path -eq ($stockBase+$_.Original) })) {
            throw "Unknown service path for $($svc.Name). See RECOVERY.md."
        }
        if ($null -eq $svc.Record) {
            if ($svc.Files.Count) { throw 'Unrecorded patch file. Verify its origin and use manual recovery. See RECOVERY.md.' }
            continue
        }
        $rec=$null
        try { $rec=ConvertFrom-Json -InputObject $svc.Record -ErrorAction Stop } catch {}
        if (!($rec -and $rec.PSObject.Properties['preparing']) -and !(Test-RecordShape $rec)) {
            $files=@($svc.Files)
            $choices=@($known | Where-Object {
                $files.Count -eq 1 -and $_.Profile -ceq $files[0] -and $svc.Path -eq ($stockBase+$_.Original)
            })
            if (!$files.Count) {
                $choices=@(Get-StockChoices $Rows $Services | Where-Object Service -eq $svc.Name)
                if ($rec -and $rec.PSObject.Properties['profile'] -and $rec.profile) {
                    $choices=@($choices | Where-Object Profile -eq $rec.profile)
                } elseif ($choices.Count -eq 2 -and (($choices.Profile | Sort-Object) -join ',') -eq 'ASUS_STX,Uni180a_STX') {
                    $choices=@($choices[0])
                }
            }
            if ($choices.Count -ne 1) {throw 'Setup cannot identify one patch file. Keep the files. See patcher\RECOVERY.md.'}
            $found+=[pscustomobject]@{Row=$choices[0];Phase='Damaged'}
            continue
        }
        $match = @($known | Where-Object {
            $_.Profile -eq $rec.profile -and $svc.Path -eq ($stockBase+$_.Original)
        })
        if ($match.Count -ne 1 -or ($svc.Files | Where-Object { $_ -cne $match[0].Profile })) {
            throw 'Patch files or record do not match the original service. See RECOVERY.md.'
        }
        $phase=if ($rec.PSObject.Properties['preparing']) {'Preparing'} else {'Record'}
        $found += [pscustomobject]@{Row=$match[0]; Phase=$phase}
    }
    if ($found.Count -gt 1) { throw 'Multiple patches detected. Recover each separately using RECOVERY.md.' }
    if ($found.Count) { return $found[0] }
}

function Get-StockChoices($Rows, $Services) {
    $cards = @(Get-CimInstance Win32_PnPEntity -Filter "Service='cmudaxp' OR Service='STXIIService'")
    if ($cards.Count -ne 1) { throw 'Keep the sound card installed until cleanup finishes. Check the card in Device Manager.' }
    $dev = $cards[0]
    if ($dev.PNPDeviceID -notmatch '^PCI\\VEN_13F6&DEV_8788&SUBSYS_(835C1043|85F41043)(?:&REV_[0-9A-F]{2})?\\[^\\]+$') {
        throw 'Unsupported hardware. Only the Essence STX and STX II are supported.'
    }
    $subsystem = $Matches[1]
    $svc = @($Services | Where-Object Name -eq $dev.Service)
    if ($svc.Count -ne 1) { throw 'No matching Xonar service. Check the installed driver.' }
    $drivers = Join-Path ([Environment]::SystemDirectory) 'drivers'
    $reg = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Enum\$($dev.PNPDeviceID)"
    $info = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$($reg.Driver)"
    if ($info.InfPath -notmatch '^oem[0-9]+\.inf$') { throw 'Unknown installed INF name.' }
    $inf = (Get-FileHash -LiteralPath (Join-Path ([Environment]::SystemDirectory) "..\INF\$($info.InfPath)") -Algorithm SHA256).Hash
    foreach ($r in $Rows) {
        if ($r.Service -ne $dev.Service -or $r.Subsystem -ne $subsystem -or $r.Version -ne $info.DriverVersion -or
            $r.INF_SHA256 -ne $inf -or $svc[0].Path -ne ($stockBase+$r.Original)) { continue }
        $hash = (Get-FileHash -LiteralPath (Join-Path $drivers $r.Original) -Algorithm SHA256).Hash
        if ($hash -eq $r.SYS_SHA256) { $r }
    }
}

function Select-StockProfile($Choices, $Expected, $ReadOnly) {
    if ($Choices.Count -eq 1) { return $Choices[0] }
    if ($Choices.Count -ne 2 -or (($Choices.Profile | Sort-Object) -join ',') -cne 'ASUS_STX,Uni180a_STX') {
        throw 'No unique supported driver match. Compare the installed package with GUIDE.md. No patch applied.'
    }
    Write-Section 'Driver package'
    Write-Host '  These two packages use the same driver files.'
    Write-Host '  1. ASUS STX'
    Write-Host '  2. UNi Xonar 1.80a R3 for STX'
    Write-Host ''
    if ($ReadOnly) { return ($Choices | Where-Object Profile -ceq 'ASUS_STX') }
    if (!$Expected) {
        $choice = Read-Host '  Select your package [1/2]. Press Enter to exit'
        if ($choice -eq '1') { $Expected='ASUS_STX' }
        elseif ($choice -eq '2') { $Expected='Uni180a_STX' }
        else { return }
    }
    $Choices | Where-Object Profile -ceq $Expected
}

function Test-ReloadVerified($Status) {
    return ($Status -and $Status.PSObject.Properties['LiveVerified'] -and $Status.LiveVerified -eq $true)
}
function Test-RestartEligible($Status) {
    if (!$Status.BindingOK) {return $false}
    if ($Status.DeviceProblemCodes -ceq '14') {return $true}
    return ($Status.DeviceAndBindingOK -and $Status.DeviceProblemCodes -ceq '0' -and $Status.ServiceState -eq 'Running')
}
function Get-NextAction($Phase, $Status) {
    if ($Phase -eq 'Trial') { return 'Restore' }
    if ($Status.ImageState -eq 'Unavailable') {
        throw 'Windows cannot list the drivers in use. Keep the patch files. See patcher\RECOVERY.md.'
    }
    if ($Phase -eq 'Record' -and $Status.StockHashOK -and $Status.TrialIdentityOK -and
        $Status.RestoreUtc -and $Status.LastBootUtc -le $Status.RestoreUtc -and !(Test-ReloadVerified $Status)) { return 'Restart' }
    if (!$Status.StockHashOK -or !$Status.DeviceAndBindingOK -or $Status.ServiceState -ne 'Running') {
        throw 'The original driver or the sound card failed the checks. Keep the card installed until cleanup finishes. See RECOVERY.md.'
    }
    if ($Phase -eq 'Stock') {
        if ($Status.Result -ne 'STOCK CONFIGURED' -or $Status.RecordedRelease -or $Status.StageUtc -or
            $Status.SignedHash -or $Status.PendingHash) { throw 'An earlier patch may remain. See RECOVERY.md.' }
        return 'Stage'
    }
    if ($Phase -ne 'Record' -or !$Status.TrialIdentityOK) {
        throw 'The installation record does not match a supported release. Use the original release and RECOVERY.md.'
    }
    if (!$Status.RestoreUtc) { return 'Restore' }
    if ($Status.Result -notin @('STOCK CONFIGURED','STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT')) {
        throw 'Setup cannot confirm that Windows uses the original driver. See RECOVERY.md.'
    }
    foreach ($hash in @($Status.SignedHash,$Status.PendingHash)) {
        if ($hash -and $hash -ne $Status.RecordedHash) { throw 'Unexpected leftover file. See RECOVERY.md.' }
    }
    return 'Clean'
}

function Test-Administrator {
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Test-BootReady($Status, $SecureBootEnabled) {
    return ($SecureBootEnabled -eq 0 -and $Status.TestMode -is [bool] -and $Status.TestMode)
}
function Write-Section([string]$Title) {
    Write-Host ''
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * $Title.Length)) -ForegroundColor DarkGray
}
function Get-SecureBootFlag {
    try {
        $flag=(Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop).UEFISecureBootEnabled
        if ($flag -is [int] -and $flag -in 0,1) {return $flag}
    } catch {}
    throw 'Setup cannot check Secure Boot. Stop setup. Check Secure Boot State in System Information.'
}
function Read-ModeRecord {
    $key=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\XonarSTXNoisePatcher',$false)
    if (!$key) { return }
    try {
        $raw=$key.GetValue('TestModeV1')
        if ($null -eq $raw) { return }
        $r=ConvertFrom-Json -InputObject $raw
        if ($r -is [array] -or $r.Loader -isnot [string] -or $r.Before -isnot [string] -or
            $r.Profile -isnot [string] -or $r.Loader -notmatch '^\{[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\}$' -or
            $r.Before -notin 'Absent','Off' -or $r.Profile -notmatch '^(ASUS|Uni180[ab]|Uni181a)_STX(II)?$') {
            throw 'Invalid Test Mode record. Check RECOVERY.md.'
        }
        return $r
    } finally { $key.Dispose() }
}
function Save-ModeRecord($Record) {
    $key=[Microsoft.Win32.Registry]::LocalMachine.CreateSubKey('SOFTWARE\XonarSTXNoisePatcher')
    try {
        if ($null -eq $Record) { $key.DeleteValue('TestModeV1',$false) }
        else { $key.SetValue('TestModeV1',($Record | ConvertTo-Json -Compress),[Microsoft.Win32.RegistryValueKind]::String) }
        $key.Flush()
    } finally { $key.Dispose() }
}

# BCDEdit /v identifies the running loader by GUID. Use typed BCD elements
# to read the setting without interpreting translated Yes/No text.
function Get-LoaderMode {
    $tool=Join-Path ([Environment]::SystemDirectory) 'bcdedit.exe'
    $lines=& $tool /enum '{current}' /v
    if ($LASTEXITCODE -ne 0) { throw 'Windows could not read the current boot entry.' }
    $id=[regex]::Match(($lines -join [Environment]::NewLine),'\{[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}\}').Value
    if (!$id) { throw 'Cannot identify the current Windows boot entry.' }
    $scope=[System.Management.ManagementScope]::new('\\.\root\WMI')
    $scope.Options.EnablePrivileges=$true
    $scope.Options.Impersonation=[System.Management.ImpersonationLevel]::Impersonate
    $path=[System.Management.ManagementPath]::new(('BcdObject.Id="{0}",StoreFilePath=""' -f $id))
    $obj=[System.Management.ManagementObject]::new($scope,$path,$null)
    try {
        $result=$obj.InvokeMethod('EnumerateElements',$null,$null)
        if (!$result['ReturnValue'] -or !$result['Elements']) { throw 'Windows could not read boot options.' }
        $flags=@($result['Elements'] | Where-Object { $_['Type'] -eq 0x16000049 })
        $mode='Absent'
        if ($flags.Count) {
            if ($flags.Count -ne 1 -or $flags[0]['Boolean'] -isnot [bool]) { throw 'Test Mode setting is ambiguous.' }
            $mode=if ($flags[0]['Boolean']) {'On'} else {'Off'}
        }
        return [pscustomobject]@{Loader=$id; Mode=$mode}
    } finally { $obj.Dispose() }
}
function Set-LoaderMode($Entry,[ValidateSet('On','Off','Absent')]$Mode) {
    $tool=Join-Path ([Environment]::SystemDirectory) 'bcdedit.exe'
    $current=Get-LoaderMode
    if ($current.Loader -ne $Entry.Loader -or $current.Mode -ne $Entry.Mode) { throw 'Boot settings changed. Reopen the launcher.' }
    if ($Mode -eq 'Absent') { $output=& $tool /deletevalue '{current}' testsigning 2>&1 }
    elseif ($Mode -eq 'On') { $output=& $tool /set '{current}' testsigning on 2>&1 }
    else { $output=& $tool /set '{current}' testsigning off 2>&1 }
    if ($LASTEXITCODE -ne 0) { throw "Windows rejected the Test Mode change. $output" }
    $after=Get-LoaderMode
    if ($after.Loader -ne $Entry.Loader -or $after.Mode -ne $Mode) {
        throw 'Cannot verify the boot change. Do not restart until you check RECOVERY.md.'
    }
}
function Update-ModeSetting($Row,[bool]$Enable,[bool]$DeferredRestart=$false) {
    # Caller holds the same change lock used by Stage/Restore/Clean.
    if ($Enable) { Confirm-StockPath $Row } else { Confirm-NoTrial }
    $r=Read-ModeRecord
    $entry=Get-LoaderMode
    if ($Enable) {
        $status=Invoke-Engine $Row Status
        if ($status.Result -ne 'STOCK CONFIGURED' -or $status.TestMode -ne $false -or
            $status.StageUtc -or !$status.StockHashOK -or !$status.DeviceAndBindingOK -or (Get-SecureBootFlag) -ne 0) {
            throw 'Driver or boot state changed. Check your setup again.'
        }
        if ($entry.Mode -eq 'On') {
            Write-Host '  Test Mode is already set for the next restart. No change made.'
            return
        }
        if ($r) { throw 'An earlier Test Mode change is recorded. Run restore.cmd first.' }
        if ($entry.Mode -notin 'Absent','Off') { throw 'Unrecognized Test Mode setting.' }
        $new=[pscustomobject]@{Profile=$Row.Profile;Loader=$entry.Loader;Before=$entry.Mode;Confirmed=$false}
        Save-ModeRecord $new
        $saved=Read-ModeRecord
        if (!$saved -or $saved.Loader -ne $entry.Loader -or $saved.Profile -ne $Row.Profile -or $saved.Before -ne $entry.Mode) {
            throw 'Cannot verify recovery information. Boot settings were not edited.'
        }
        Set-LoaderMode $entry On
        $new.Confirmed=$true
        Save-ModeRecord $new
        Write-Host '  Windows will turn on Test Mode at the next restart.'
    } else {
        if (!$r -or $r.Profile -ne $Row.Profile) { throw 'No matching boot record. Test Mode was left alone.' }
        if ($r.Loader -ne $entry.Loader) {
            Write-Warning 'Different Windows boot entry. The previous entry may still have Test Mode enabled.'
            Write-Host '  Save the previous entry ID and check that entry separately.'
            Write-Host "  Previous entry    $($r.Loader)"
            Write-Host "  Previous setting  $($r.Before)"
            Write-Host '  This action does not change either boot entry.'
            if ((Read-Host '  Type RETIRE to delete only this record') -cne 'RETIRE') {
                throw 'No matching loader. Record retained.'
            }
            Save-ModeRecord $null
            Write-Host '  Old record retired. No boot change made.'
            return
        }
        if ($entry.Mode -eq 'On') {
            if (!$r.PSObject.Properties['Confirmed'] -or $r.Confirmed -isnot [bool] -or !$r.Confirmed) {
                Write-Warning 'Setup cannot prove who enabled Test Mode. Check for other test drivers.'
                if ((Read-Host 'Type UNDO to restore the recorded setting anyway') -cne 'UNDO') { throw 'Unconfirmed change retained.' }
            }
            Set-LoaderMode $entry $r.Before
        } elseif ($entry.Mode -notin 'Off','Absent') { throw 'Unexpected boot value.' }
        Save-ModeRecord $null
        Write-Host '  Test Mode will be off at the next Windows start.'
        if ($entry.Mode -eq 'On' -and !$DeferredRestart) {
            Write-Host '  Save your work.'
            Write-Host '  Select Start > Power > Restart.' -ForegroundColor Yellow
        }
    }
}
function Invoke-ModeChange($Row,[bool]$Enable,[bool]$DeferredRestart=$false) {
    $script:changeStarted=$true
    if (!(Test-Administrator)) { throw 'Test Mode changes require administrator approval.' }
    $lock=[Threading.Mutex]::new($false,'Global\XonarTrial03-Change')
    $held=$false
    try {
        try { $held=$lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held=$true }
        if (!$held) { throw 'Another setup is running.' }
        Update-ModeSetting $Row $Enable $DeferredRestart
    } finally {
        if ($held) { $lock.ReleaseMutex() }
        $lock.Dispose()
    }
}
function Write-Detail([string]$Text) {
    # Preserve identifiers. Wrap at word boundaries on narrow consoles.
    $width=68
    try { $width=[Math]::Max(24,[Math]::Min(68,$Host.UI.RawUI.WindowSize.Width-5)) } catch {}
    foreach ($paragraph in ($Text -split '\r?\n')) {
        $line=''
        foreach ($word in ($paragraph.Trim() -split '\s+')) {
            if ($line -and $line.Length+1+$word.Length -gt $width) {
                Write-Host "  $line"
                $line=''
            }
            $line=($line+' '+$word).TrimStart()
        }
        Write-Host "  $line"
    }
}
function Get-EncryptionStatus {
    try {
        $drive=[IO.Path]::GetPathRoot([Environment]::SystemDirectory).TrimEnd('\')
        $v=Get-CimInstance -Namespace 'root/CIMV2/Security/MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -Filter "DriveLetter='$drive'" -ErrorAction Stop
        if ($null -ne $v -and $null -ne $v.ProtectionStatus) {
            if ($v.ProtectionStatus -eq 1) { return 'On' }
            if ($v.ProtectionStatus -eq 0) { return 'Off or suspended' }
        }
    } catch {}
    return 'Unknown'
}
function Show-EncryptionWarning {
    $protection=Get-EncryptionStatus
    Write-Section 'BitLocker on the Windows drive'
    switch ($protection) {
        'On' { Write-Host '  BitLocker protection is on.' }
        'Off or suspended' {
            Write-Host '  BitLocker protection is off or suspended.'
            Write-Host '  The drive can still contain encrypted data.'
        }
        default { Write-Host '  Setup cannot check BitLocker protection.' }
    }
    Write-Host ''
    Write-Host '  A change to Test Mode can start BitLocker recovery.'
    Write-Host '  Windows can then ask for your key before it starts.'
    Write-Host ''
    if ($protection -ne 'On') {
        Write-Host '  If you know the drive is not encrypted, skip these steps.'
        Write-Host '  If you are not sure, do these steps.'
    }
    Write-Host '  1. Make sure you can get your 48-digit key without this PC.'
    Write-Host '  2. If you cannot get the key, press Enter at the next question.'
    Write-Host '  Do not type your key in this window.' -ForegroundColor Yellow
}
function Confirm-NoTrial {
    $known=@(Import-Csv -LiteralPath $manifest)
    foreach ($service in @(Get-ServiceSnapshot $known)) {
        $stock=@($known | Where-Object Service -eq $service.Name | ForEach-Object { $stockBase+$_.Original })
        if ($service.Legacy -or $service.Path -notin $stock) {
            throw 'Restore the original driver first. Setup cannot confirm the original driver path.'
        }
    }
}
function Complete-ModeRecovery([switch]$PendingRestart) {
    try {
        Confirm-NoTrial
        Offer-ModeRestore -DeferredRestart ([bool]$PendingRestart)
        return $true
    } catch {
        $script:modeIncomplete=$true
        Write-Host '  Setup could not complete Test Mode recovery.' -ForegroundColor Yellow
        Write-Host '  The driver result did not change.'
        Write-Host '  Check the Test Mode setting before you restart Windows.'
        Write-Detail $_.Exception.Message
        Write-Host '  Retry restore.cmd or follow patcher\RECOVERY.md.'
        return $false
    }
}
function Show-ModeWarning {
    Write-Host '  The patched driver has a local test signature.'
    Write-Host '  Windows needs Test Mode to load this driver.'
    Write-Host ''
    Write-Host '  Test Mode lets Windows load other test-signed drivers, too.'
    Write-Host '  This reduces protection for the entire PC.'
    Write-Host '  Some games with anti-cheat software can stop working.'
    Write-Host ''
    Write-Host '  You must restart Windows to turn on Test Mode.'
    Write-Host '  This step does not install the patch.'
    Write-Host '  To turn off Test Mode later, use restore.cmd.'
    Show-EncryptionWarning
}
function Offer-ModeRestore($Row,[bool]$DeferredRestart=$false) {
    $r=Read-ModeRecord
    Write-Section 'Windows Test Mode'
    if (!$r) {
        Write-Host '  Setup has no record of a Test Mode change.'
        Write-Host '  Setup did not change Test Mode.'
        return
    }
    $Row=[pscustomobject]@{Profile=$r.Profile}
    Write-Host '  Setup recorded that Test Mode was off before installation.'
    Write-Host '  If you change Test Mode, you must restart Windows.'
    Write-Host '  Other test-signed drivers can stop working if you turn it off.'
    Show-EncryptionWarning
    Write-Section 'Turn off Test Mode'
    Write-Host '  Press Enter to keep the current setting.'
    Write-Host ''
    if ((Read-Host '  Turn off Test Mode at the next Windows restart? [Y/N]') -ine 'y') {
        Write-Host '  Setup did not change Test Mode.'
        Write-Host '  To change it later, run restore.cmd.'
        return
    }
    Invoke-ModeChange $Row $false $DeferredRestart
}


function Get-SigningTool {
    $root = [Environment]::GetFolderPath('ProgramFilesX86')
    $tools = @(Get-ChildItem "$root\Windows Kits\10\bin\*\x64\signtool.exe" -File -ErrorAction SilentlyContinue | Sort-Object FullName)
    if (!$tools.Count) { return }
    $sig = Get-AuthenticodeSignature -LiteralPath $tools[-1].FullName
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation,') {
        throw 'Windows could not verify the Microsoft signature on SignTool.'
    }
    $tools[-1].FullName
}
function Find-WinGet {
    # The user-writable app execution alias is unsuitable for an elevated process.
    try {
        $package=Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction Stop
        if (!$package -or $package.PackageFamilyName -cne 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe') {return}
        $base=[IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'),'WindowsApps')
        $dir=[IO.Path]::GetFullPath($package.InstallLocation)
        if ([IO.Path]::GetDirectoryName($dir) -ne $base -or
            [IO.Path]::GetFileName($dir) -notmatch '^Microsoft\.DesktopAppInstaller_[0-9.]+_x64__8wekyb3d8bbwe$') {return}
        $path=[IO.Path]::Combine($dir,'winget.exe')
        foreach ($item in $dir,$path) {
            if ([IO.File]::GetAttributes($item) -band [IO.FileAttributes]::ReparsePoint) {return}
        }
        $sig=Get-AuthenticodeSignature -LiteralPath $path
        if ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match 'O=Microsoft Corporation,') {return $path}
    } catch {
        Write-Warning 'Windows could not inspect the installed App Installer package. Use the manual SDK download in GUIDE.md.'
        return
    }
}
function Confirm-SigningTools {
    if (!(Get-Command New-SelfSignedCertificate -CommandType Cmdlet -ErrorAction SilentlyContinue)) {
        throw 'The Windows PKI cmdlets are missing. See GUIDE.md.'
    }
    if (Get-SigningTool) { return }
    $winget = Find-WinGet
    if (!$winget) {
        throw 'Install Windows SDK Signing Tools for Desktop Apps ONLY. No verified WinGet installation was found. Skip the full SDK. Reopen run-patch.cmd.'
    }
    Write-Section 'Install only the signing tool'
    Write-Host '  You do not need the full Windows SDK.' -ForegroundColor Yellow
    Write-Host ''
    Write-Host '  1. For a new SDK, clear the default selections.'
    Write-Host '     For an existing SDK, keep the features that you use.'
    Write-Host '  2. Select ONLY this additional component.' -ForegroundColor Yellow
    Write-Host '     Windows SDK Signing Tools for Desktop Apps' -ForegroundColor Green
    Write-Host '  3. Read the terms.'
    Write-Host '  4. If you agree, select Install.'
    Write-Host ''
    if ((Read-Host 'Open Microsoft Windows SDK setup now? [Y/N]') -ine 'y') { throw 'SDK setup declined.' }
    & $winget install --id Microsoft.WindowsSDK.10.0.26100 --exact --source winget --interactive | Out-Host
    if ($LASTEXITCODE -ne 0 -or !(Get-SigningTool)) {
        throw 'SignTool is unavailable. Modify the installed SDK to add only Windows SDK Signing Tools for Desktop Apps, then reopen run-patch.cmd.'
    }
}

# Only this fixed block crosses UAC. Its arguments are a path encoded as data,
# pinned digests and validated identifiers. Do not load scripts from the ZIP here.
function Invoke-ProtectedSetup($Location,$Pins,$Mode) {
    $ErrorActionPreference='Stop'
    $env:PSModulePath=[IO.Path]::Combine($PSHOME,'Modules')+';'+[IO.Path]::Combine([Environment]::SystemDirectory,'WindowsPowerShell\v1.0\Modules')
    $dir=$null
    $files='Start.ps1','Xonar.ps1','profiles.csv'
    $result=1
    try {
        $src=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Location))
        $expected=$Pins.Split(',')
        $base=[Environment]::GetFolderPath('ProgramFiles')
        if (!$base -or ([IO.File]::GetAttributes($base) -band [IO.FileAttributes]::ReparsePoint)) { throw 'Cannot locate protected Program Files.' }
        $folder=[IO.DirectoryInfo]::new([IO.Path]::Combine($base,('XonarSetup-'+[guid]::NewGuid().ToString('N'))))
        if ($folder.Exists) { throw 'Unexpected setup directory.' }
        $acl=[Security.AccessControl.DirectorySecurity]::new()
        $acl.SetSecurityDescriptorSddlForm('O:BAG:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)')
        [IO.FileSystemAclExtensions]::Create($folder,$acl)
        $dir=$folder.FullName
        for ($i=0;$i -lt $files.Count;$i++) {
            $from=[IO.Path]::Combine($src,$files[$i])
            $to=[IO.Path]::Combine($dir,$files[$i])
            if ([IO.File]::GetAttributes($from) -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected source link.' }
            $bytes=[IO.File]::ReadAllBytes($from)
            if ([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)) -cne $expected[$i]) { throw 'Package changed during elevation.' }
            [IO.File]::WriteAllBytes($to,$bytes)
            if ([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes($to))) -cne $expected[$i]) { throw 'Protected copy mismatch.' }
        }
        $options=@('-ProtectedSession')
        if ($Mode -ceq 'Restore') { $options+='-RestoreOnly' }
        elseif ($Mode -cne 'Patch') { throw 'Invalid launcher mode.' }
        & ([IO.Path]::Combine($PSHOME,'pwsh.exe')) -NoLogo -NoProfile -File ([IO.Path]::Combine($dir,'Start.ps1')) @options
        $result=$LASTEXITCODE
    } catch {
        Write-Host $_.Exception.Message -ForegroundColor Red
        Write-Host 'Setup stopped. See patcher\RECOVERY.md before restarting.'
    } finally {
        if ($dir) {
            try {
                foreach ($file in $files) { [IO.File]::Delete([IO.Path]::Combine($dir,$file)) }
                [IO.Directory]::Delete($dir,$false)
            } catch {
                Write-Warning ('Setup result unchanged. Temporary setup files remain in '+$dir)
            }
        }
    }
    Write-Host ''
    [void](Read-Host '  Press Enter to close')
    exit $result
}
function Get-BootstrapCommand($Folder,$Pins,$Mode) {
    if ($Mode -cnotin 'Patch','Restore' -or
        $Pins -cnotmatch '\A[A-F0-9]{64}(,[A-F0-9]{64}){2}\z') { throw 'Invalid elevation request.' }
    $encodedPath=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Folder))
    $block=${function:Invoke-ProtectedSetup}.ToString()
    if ($block.Contains('"')) { throw 'Unexpected bootstrap quoting.' }
    return "& { $block } '$encodedPath' '$Pins' '$Mode'"
}
function Request-Administrator([bool]$Recovery) {
    # Only the current installed Microsoft host can be elevated. Pass no free-form input.
    $exe = Join-Path $PSHOME 'pwsh.exe'
    $pf = [regex]::Escape([Environment]::GetFolderPath('ProgramFiles'))
    if ($PSHOME -notmatch "^$pf\\(?:PowerShell\\7|WindowsApps\\Microsoft\.PowerShell_[0-9.]+_x64__8wekyb3d8bbwe)$") {
        throw 'Use the installed Microsoft PowerShell x64 host. See GUIDE.md.'
    }
    $sig = Get-AuthenticodeSignature -LiteralPath $exe
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation,') {
        throw 'PowerShell could not be verified for elevation. See GUIDE.md.'
    }
    $pins=$StartPin+','+(Confirm-Inputs -ReturnPins)
    $mode=if ($Recovery) {'Restore'} else {'Patch'}
    $command=Get-BootstrapCommand $PSScriptRoot $pins $mode
    $arguments=@('-NoLogo','-NoProfile','-Command',('"'+$command+'"'))
    try {
        # The elevated console owns all interaction and the final result.
        # Return as soon as Windows starts it so the batch window can close.
        Start-Process -FilePath $exe -Verb RunAs -ArgumentList $arguments -WorkingDirectory ([Environment]::SystemDirectory)
    } catch {
        throw 'Administrator session did not start. If cancelled, no patch or boot changes were made. See patcher\GUIDE.md.'
    }
}
function Show-TestModeRestart {
    try { Clear-Host -ErrorAction Stop } catch { Write-Host '' }
    Write-Host ''
    Write-Host '  RESTART WINDOWS TO CONTINUE' -ForegroundColor Black -BackgroundColor Yellow
    Write-Host ''
    Write-Host '  THE PATCH IS NOT INSTALLED YET.' -ForegroundColor Yellow
    Write-Host '  Test Mode is set for the next Windows start.'
    Write-Host ''
    Write-Host '  1. Save your work.'
    Write-Host '  2. Select Start > Power > Restart.'
    Write-Host '  3. Sign back in.'
    Write-Host '  4. Open this folder again.'
    Write-Host '  5. Double-click run-patch.cmd AGAIN to install the patch.' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  Setup will not restart Windows or resume automatically.'
    Write-Host '  If your drive is encrypted, keep the recovery key available.'
    Write-Host ''
}
function Confirm-StockPath($Row) {
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SYSTEM\CurrentControlSet\Services\$($Row.Service)",$false)
    if (!$key) { throw 'Cannot verify the restored service.' }
    try {
        $value = $key.GetValue('ImagePath',$null,'DoNotExpandEnvironmentNames')
        if ($value -ne ($stockBase+$Row.Original) -or $key.GetValueKind('ImagePath') -ne 'ExpandString') {
            throw 'Unexpected original path after Restore. Check RECOVERY.md.'
        }
    } finally { $key.Dispose() }
    $file = Join-Path ([Environment]::SystemDirectory) "drivers\$($Row.Original)"
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $Row.SYS_SHA256) {
        throw 'Unexpected original hash after Restore. Check RECOVERY.md.'
    }
}

function Confirm-AfterAction($Row, $Action, $ExpectedLoader) {
    try { $s = Invoke-Engine $Row Status }
    catch {
        if ($Action -ne 'Restore') { throw }
        Confirm-StockPath $Row
        Write-Host '  Setup verified the original file and its path.'
        Write-Host '  Setup could not verify the driver in use.' -ForegroundColor Yellow
        Write-Host '  Keep the installation record. Read patcher\RECOVERY.md.'
        return
    }
    switch ($Action) {
        Stage {
            if ($s.Result -ne 'STAGED - RESTART REQUIRED' -or !$s.TrialIdentityOK -or !$s.TrialHashOK -or
                !$s.CandidateOK -or $s.PendingHash -or !$s.TestMode -or $s.Configured -ne ($stockBase+$Row.Trial)) {
                throw 'Setup cannot verify the new driver file. Use RECOVERY.md before restarting.'
            }
            $next=Get-LoaderMode
            if ($next.Mode -ne 'On' -or $next.Loader -ne $ExpectedLoader) {throw 'Test Mode changed during installation.'}
        }
        Restore {
            if ($s.Configured -ne ($stockBase+$Row.Original) -or !$s.StockHashOK) {
                throw 'Could not verify the restored path or original hash. See RECOVERY.md.'
            }
            if (!$s.TrialIdentityOK -or !$s.RestoreUtc) {
                Write-Warning 'Missing or mismatched record. After restarting, follow RECOVERY.md for manual cleanup.'
            }
        }
        Clean {
            if ($s.Result -ne 'STOCK CONFIGURED' -or $s.StageUtc -or $s.RecordedRelease -or $s.PendingHash -or $s.SignedHash) {
                throw 'Cleanup could not be verified. See RECOVERY.md.'
            }
            Write-Host '  Cleanup complete. The original driver is ready.' -ForegroundColor Green
        }
    }
}

function Show-InstallSuccess($Status) {
    Write-Section 'Installation result'
    Write-Host '  INSTALLATION SUCCESSFUL' -ForegroundColor Green
    Write-Host '  Sudden loud noise can still occur.' -ForegroundColor Yellow
    Write-Host ''
    if (Test-ReloadVerified $Status) {
        Write-Host '  Windows loaded the patched driver.'
        Write-Host '  You do not need to restart Windows.'
    } else {
        Write-Host '  The patched driver passed the checks after the Windows restart.'
    }
    if ($Status.ExpiryUtc) {
        Write-Host "  Certificate expiry    $($Status.ExpiryUtc.ToLocalTime().ToString('yyyy-MM-dd HH:mm')) local time"
    }
    Write-Host ''
    Write-Host '  To restore the original driver, double-click restore.cmd.'
}
function Show-DriverRestart([bool]$Install) {
    Write-Section 'Windows restart required'
    if ($Install) {
        Write-Host '  Setup prepared the patch. Installation is not complete.'
    } else {
        Write-Host '  Setup selected the original driver. Cleanup is not complete.'
        Write-Host '  Do not delete the patch files.'
    }
    Write-Host ''
    Write-Host '  1. Save your work.'
    Write-Host '  2. Select Start > Power > Restart.' -ForegroundColor Yellow
    Write-Host '  3. Sign back in.'
    if ($Install) {
        Write-Host '  4. Double-click run-patch.cmd to check the installation.'
    } else {
        Write-Host '  4. Double-click restore.cmd to finish cleanup.'
        Write-Host ''
        Write-Host '  To install the patch again, use run-patch.cmd at step 4.'
    }
}
function Show-RecoveryHold {
    Write-Section 'Recovery incomplete'
    Write-Host '  Setup selected the original driver. The patch files remain.'
    Write-Host '  Setup could not confirm the Test Mode setting.'
    Write-Host '  Do not restart Windows yet.' -ForegroundColor Yellow
    Write-Host '  Read patcher\RECOVERY.md. Then run restore.cmd again.'
}
function Show-Cleanup {
    Write-Section 'Remove the patch files'
    Write-Host '  Setup verified the original driver.'
    Write-Host '  Cleanup removes the patch files and the installation record.'
    Write-Host '  Cleanup does not change Test Mode.'
    Write-Host ''
}
function Invoke-GuidedReload($Row,$Action) {
    Write-Section 'Sound card check'
    Write-Host '  Do not close this window.'
    try {
        Invoke-Engine $Row $Action
        $s=Invoke-Engine $Row Status
        if (!(Test-ReloadVerified $s)) {throw 'Could not confirm the loaded driver.'}
        if ($Action -eq 'ReloadTrial') {
            if ($s.Result -ne 'TRIAL VERIFIED AFTER DEVICE RELOAD') {throw 'The patched driver status changed.'}
            Show-InstallSuccess $s
        } else {
            if ((Get-NextAction Record $s) -ne 'Clean') {throw 'Original driver not confirmed.'}
            Write-Host '  Windows is using the original driver.' -ForegroundColor Green
        }
        return $true
    } catch [TimeoutException] {
        $script:restartTimedOut=$true
        throw
    } catch {
        Write-Host '  Setup cannot confirm which driver is in use.' -ForegroundColor Yellow
        Write-Host '  Keep the patch files.'
        Write-Host ''
        Write-Host '  Details'
        Write-Detail ($_.Exception.Message -replace '^Refused: ','')
        return $false
    }
}
function Invoke-GuidedRestore($Row) {
    $lock=[Threading.Mutex]::new($false,'Global\XonarTrial03-Change')
    $held=$false
    try {
        try {$held=$lock.WaitOne(0)} catch [Threading.AbandonedMutexException] {$held=$true}
        if (!$held) {throw 'Another change is running.'}
        Invoke-Engine $Row Restore 6>$null
        if ($script:unreadableRecord) {
            Confirm-StockPath $Row
            throw 'Setup selected the original driver. Keep the files. Read Damaged installation record in patcher\RECOVERY.md before restarting.'
        }
        Confirm-AfterAction $Row Restore
        if (!(Invoke-GuidedReload $Row ReloadStock)) {
            Confirm-StockPath $Row
            return $false
        }
        return $true
    } finally {
        if ($held) {$lock.ReleaseMutex()}
        $lock.Dispose()
    }
}
function Invoke-CheckedStage($Row,$Loader) {
    # The engine acquires the same mutex recursively on this thread.
    $lock=[Threading.Mutex]::new($false,'Global\XonarTrial03-Change')
    $held=$false
    try {
        try {$held=$lock.WaitOne(0)} catch [Threading.AbandonedMutexException] {$held=$true}
        if (!$held) {throw 'Another change is running.'}
        $next=Get-LoaderMode
        if ($next.Mode -ne 'On' -or $next.Loader -ne $Loader) {throw 'Boot settings changed before installation.'}
        Confirm-StockPath $Row
        try {
            Invoke-Engine $Row Stage
            Confirm-AfterAction $Row Stage $Loader
        } catch {
            $reason=$_.Exception.Message
            try {
                $snapshot=@(Get-ServiceSnapshot @($Row))
                if ($snapshot.Count -ne 1) {throw 'Service missing.'}
                if ($reason -ceq 'Refused: cancelled' -and $snapshot[0].Path -eq ($stockBase+$Row.Original) -and
                    $null -eq $snapshot[0].Record -and !$snapshot[0].Files.Count -and !$snapshot[0].Legacy) {
                    Confirm-StockPath $Row
                    Write-Host '  Cancelled. No driver changes. Test Mode is unchanged.'
                    return
                }
                if ($snapshot[0].Path -eq ($stockBase+$Row.Trial)) {
                    Invoke-Engine $Row Restore 6>$null
                }
                Confirm-StockPath $Row
            } catch {throw "Do not restart. Could not verify recovery. See patcher\RECOVERY.md. $reason / $_"}
            throw "Patch incomplete. Original driver selected. Run restore.cmd before restarting. $reason"
        }
        if (!(Invoke-GuidedReload $Row ReloadTrial)) {
            try {
                $next=Get-LoaderMode
                $retry=Invoke-Engine $Row Status
                if (!$retry.StockHashOK -or !$retry.TrialIdentityOK -or !$retry.TrialHashOK -or
                    !$retry.CandidateOK -or $retry.PendingHash -or !$retry.TestMode -or
                    $retry.Configured -ne ($stockBase+$Row.Trial) -or $retry.RestoreUtc -or
                    $retry.ExpiryUtc -le [datetime]::UtcNow -or $next.Mode -ne 'On' -or $next.Loader -ne $Loader) {
                    throw 'Configuration changed. Check RECOVERY.md before restarting.'
                }
            } catch {
                $reason=$_.Exception.Message
                try {
                    Invoke-Engine $Row Restore 6>$null
                    Confirm-StockPath $Row
                } catch {
                    throw 'Setup cannot confirm the original driver. Do not restart Windows. Read patcher\RECOVERY.md.'
                }
                throw "Setup selected the original driver. Run restore.cmd before you restart Windows. $reason"
            }
            if (!(Test-RestartEligible $retry)) {
                Write-Host '  The sound card or its driver failed the checks.' -ForegroundColor Yellow
                try {
                    Invoke-Engine $Row Restore 6>$null
                    Confirm-StockPath $Row
                } catch {throw 'Setup cannot confirm the original driver. Do not restart Windows. Read patcher\RECOVERY.md.'}
                Write-Host '  Installation failed. Setup selected the original driver.'
                Show-DriverRestart $false
                $script:installFailed=$true
                return
            }
            Show-DriverRestart $true
        }
    } finally {
        if ($held) {$lock.ReleaseMutex()}
        $lock.Dispose()
    }
}
function Invoke-VerifiedCleanup($Rows,$Row,$Before) {
    # The same thread re-enters the engine's mutex. Do not hold it across prompts.
    $lock=[Threading.Mutex]::new($false,'Global\XonarTrial03-Change')
    $held=$false
    try {
        try { $held=$lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held=$true }
        if (!$held) { throw 'Another setup is running. Try again after it finishes.' }
        $services=@(Get-ServiceSnapshot $Rows)
        $current=Find-ExistingTrial $Rows $services
        if (!$current -or $current.Phase -ne 'Record' -or $current.Row.Profile -cne $Row.Profile) {
            throw 'The previous installation changed. Close this window. Open restore.cmd.'
        }
        $fresh=Invoke-Engine $Row Status
        if ((Get-NextAction Record $fresh) -ne 'Clean' -or !$fresh.RecordedHash -or
            $fresh.RecordedHash -ne $Before.RecordedHash -or $fresh.RestoreUtc -ne $Before.RestoreUtc -or
            ($fresh.LastBootUtc -le $fresh.RestoreUtc -and !(Test-ReloadVerified $fresh))) {
            throw 'Restore status changed. Close this window. Open restore.cmd.'
        }
        Invoke-Engine $Row Check 6>$null
        Invoke-Engine $Row Clean 6>$null
        Confirm-AfterAction $Row Clean
        $services=@(Get-ServiceSnapshot $Rows)
        if (Find-ExistingTrial $Rows $services) { throw 'Cleanup is incomplete. See patcher\RECOVERY.md.' }
        $matched=@(Get-StockChoices $Rows $services | Where-Object Profile -CEQ $Row.Profile)
        if ($matched.Count -ne 1) { throw 'The original card or driver no longer matches. Setup stopped.' }
    } finally {
        if ($held) { $lock.ReleaseMutex() }
        $lock.Dispose()
    }
}
function Start-Guide {
    if (![Environment]::Is64BitProcess -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64' -or [Environment]::OSVersion.Version.Build -lt 22000) {
        throw 'Windows 11 x64 and 64-bit PowerShell 7.4 or later are required.'
    }
    if (!$CheckOnly -and (!$ProtectedSession -or !(Test-Administrator))) { throw 'Administrator approval is required.' }
    Confirm-Inputs
    $rows = @(Import-Csv -LiteralPath $manifest)
    $services = @(Get-ServiceSnapshot $rows)
    $existing = Find-ExistingTrial $rows $services
    if ($RestoreOnly -and !$existing -and !$CheckOnly) {
        Write-Section 'Original driver'
        Write-Host '  Setup found no patch to remove.'
        [void](Complete-ModeRecovery)
        return
    }
    if ($existing) {
        $row = $existing.Row
        $phase = $existing.Phase
    } else {
        $phase = 'Stock'
        $choices = @(Get-StockChoices $rows $services)
        $selection=''
        if (!$CheckOnly -and $choices.Count -eq 2) {
            $prior=Read-ModeRecord
            if ($prior -and $prior.Profile -cin $choices.Profile) { $selection=$prior.Profile }
        }
        $row = Select-StockProfile $choices $selection $CheckOnly
        if (!$row) {
            Write-Host 'No profile selected. Exiting.'
            return
        }
    }
    Write-Section 'Sound card'
    $card=if ($row.Profile -like '*_STXII') {'Essence STX II'} else {'Essence STX'}
    Write-Host "  $card   |   Driver $($row.Version)"
    Write-Host "  Package   $($row.Profile.Split('_')[0])"
    $patchLauncher=!$RestoreOnly -and !$CheckOnly
    if ($phase -eq 'Damaged') {
        if (!$RestoreOnly -or $CheckOnly) {throw 'The installation record is damaged. Open restore.cmd.'}
        Write-Section 'Damaged installation record'
        Write-Host '  Keep the card installed. Setup must verify the original driver.'
        Invoke-Engine $row RepairRecord
        Confirm-AfterAction $row Clean
        [void](Complete-ModeRecovery)
        return
    }
    if ($phase -eq 'Preparing') {
        if ($patchLauncher -or $CheckOnly) {throw 'Interrupted preparation. Run restore.cmd.'}
        Write-Section 'Interrupted signing'
        Write-Host '  Check temporary certificates as described in patcher\RECOVERY.md.'
        if ((Read-Host '  Cancel preparation and remove the verified pending copy? [Y/N]') -ine 'y') {return}
        # Failed cancellations use the entry-point fallback exactly once.
        $script:changeStarted=$true
        Invoke-Engine $row CancelPreparation
        Write-Host '  Setup cancelled the installation. The original driver is selected.'
        [void](Complete-ModeRecovery)
        return
    }
    if ($phase -eq 'Stock') { Invoke-Engine $row Check 6>$null }
    $script:unreadableRecord=$false
    $s=$null
    try { $s=Invoke-Engine $row Status }
    catch {
        if ($phase -ne 'Trial') { throw }
        $raw=@($services | Where-Object Name -eq $row.Service)[0].Record
        $record=$null
        try {$record=ConvertFrom-Json -InputObject $raw -ErrorAction Stop} catch {}
        $script:unreadableRecord=!(Test-RecordShape $record)
        Write-Warning 'Status unavailable. Only recovery of the verified original is available.'
    }
    if ($patchLauncher -and $phase -eq 'Trial') {
        if (!$s) {throw 'Installation could not be verified. See patcher\RECOVERY.md and use restore.cmd.'}
        try { $bootMode=(Get-LoaderMode).Mode } catch { $bootMode='Unknown' }
        if ($bootMode -ne 'On') {
            throw 'Setup cannot confirm Test Mode for the next Windows start. Do not restart Windows. Run restore.cmd.'
        }
        if ($s.Result -like 'CERTIFICATE EXPIRED*') {throw 'The signing certificate expired. Run restore.cmd.'}
        if ($s.ImageState -eq 'Unavailable') {
            throw 'Windows cannot list the drivers in use. Setup cannot verify the patch. Keep the files. Read patcher\RECOVERY.md.'
        }
        if ($s.DeviceProblemCodes -ceq '14' -and $s.BindingOK -and $s.TestMode -and
            $s.StockHashOK -and $s.TrialIdentityOK -and $s.TrialHashOK -and $s.CandidateOK -and
            !$s.PendingHash -and !$s.RestoreUtc -and $s.ExpiryUtc -gt [datetime]::UtcNow -and
            $s.Configured -eq ($stockBase+$row.Trial)) {
            Show-DriverRestart $true
            return
        }
        switch ($s.Result) {
            {$_ -in 'TRIAL VERIFIED AFTER DEVICE RELOAD','TRIAL CONSISTENT AFTER RESTART'} {
                Show-InstallSuccess $s
                return
            }
            'STAGED - RESTART REQUIRED' {
                Show-DriverRestart $true
                return
            }
            default {throw 'Installation could not be verified. Do not restart Windows. Run restore.cmd. See patcher\RECOVERY.md.'}
        }
    }
    $afterCleanup=$false
    if ($patchLauncher -and $phase -eq 'Record') {
        $next=Get-NextAction $phase $s
        if ($next -eq 'Restart') {
            Show-DriverRestart $false
            return
        }
        if ($next -ne 'Clean' -or !$s.RecordedHash -or !$s.LastBootUtc -or ($s.LastBootUtc -le $s.RestoreUtc -and !(Test-ReloadVerified $s))) {
            throw 'A completed restore could not be verified. Open restore.cmd to finish recovery.'
        }
        Invoke-Engine $row Check 6>$null
        Write-Section 'Finish cleanup and reinstall'
        Write-Host '  The original driver is running.'
        Write-Host '  Cleanup removes the previous patch files and setup record.'
        Write-Host '  Cleanup does not change Test Mode.'
        Write-Host '  You must approve the new installation separately.'
        Write-Host ''
        if ((Read-Host '  Finish cleanup and continue installation? [Y/N]') -ine 'y') {
            Write-Host '  Setup stopped. No files or settings changed.'
            return
        }
        Invoke-VerifiedCleanup $rows $row $s
        $afterCleanup=$true
        $phase='Stock'
        Invoke-Engine $row Check 6>$null
        $s=Invoke-Engine $row Status
    }
    $action=Get-NextAction $phase $s
    Write-Section 'Current setup'
    if ($phase -eq 'Stock') {
        Write-Host '  Compatible. The original driver is selected.' -ForegroundColor Green
    } elseif ($s) {
        switch ($s.Result) {
            'STAGED - RESTART REQUIRED' { Write-Host '  Windows has not confirmed the patched driver.' }
            {$_ -in 'TRIAL VERIFIED AFTER DEVICE RELOAD','TRIAL CONSISTENT AFTER RESTART'} {
                Write-Host '  The patched driver passed the checks.'
            }
            {$_ -like 'STOCK CONFIGURED - VERIFY RESTART BEFORE CLEANUP*'} { Write-Host '  The original driver will load at the next Windows start.' }
            'STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT' { Write-Host '  Setup found files from the previous installation.' }
            default { Write-Detail $s.Result }
        }
    }
    if ($s) {
        $mode=if ($s.TestMode) {'On'} else {'Off'}
        Write-Host "  Test Mode now    $mode"
        if ($phase -eq 'Trial' -and $s.ExpiryUtc) { Write-Host "  Signing certificate expires $($s.ExpiryUtc.ToLocalTime().ToString('yyyy-MM-dd HH:mm')) local time." }
    }
    if ($CheckOnly) {
        if ($action -eq 'Clean') { Invoke-Engine $row Check 6>$null }
        if (!$s -or ($phase -eq 'Trial' -and $s.Result -notin @('STAGED - RESTART REQUIRED','TRIAL VERIFIED AFTER DEVICE RELOAD','TRIAL CONSISTENT AFTER RESTART'))) {
            throw 'Setup cannot verify the patched driver. See RECOVERY.md.'
        }
        Write-Host '  Read-only check finished.'
        return
    }
    if ($action -eq 'Clean') {
        if (!$RestoreOnly) {throw 'Open restore.cmd to finish recovery.'}
        Show-Cleanup
        Invoke-VerifiedCleanup $rows $row $s
        [void](Complete-ModeRecovery)
        return
    }
    if ($action -eq 'Stage' -and !$s.TestMode) { $action='EnableMode' }
    if ($action -eq 'Restart') {
        if (Complete-ModeRecovery -PendingRestart) { Show-DriverRestart $false }
        else { Show-RecoveryHold }
        return
    }
    if ($action -eq 'EnableMode') {
        Write-Section 'Test Mode required'
        if ((Get-SecureBootFlag) -ne 0) {
            Write-Host '  Secure Boot is enabled. Setup cannot turn on Test Mode.'
            if ($afterCleanup) { Write-Host '  Cleanup complete. Patch not installed.' }
            Write-Host '  No boot changes made. See GUIDE.md for requirements.'
            return
        }
        Show-ModeWarning
        Write-Host ''
        Write-Section 'Turn on Test Mode'
        Write-Host '  Press Enter to cancel.'
        Write-Host ''
        $question='  Turn on Test Mode at the next Windows restart? [Y/N]'
        if ((Read-Host $question) -ine 'y') {
            if ($afterCleanup) { Write-Host '  Cleanup complete. Patch not installed.' }
            else { Write-Host '  No changes made.' }
            return
        }
        Invoke-ModeChange $row $true
        Show-TestModeRestart
        return
    }
    if ($action -eq 'Stage') {
        Write-Section 'Prepare the patched driver'
        Write-Host '  Setup will sign a copy of the driver.'
        Write-Host '  Setup keeps the original driver file.'
        Write-Host '  The certificate is valid for 10 years.'
        Write-Host '  Setup does not restore the original driver automatically.'
        Write-Host ''
        Write-Host "  Original file    $($row.Original)"
        Write-Host "  Driver service   $($row.Service)"
        $question='  Prepare the patch and restart the sound card? [Y/N]'
    } elseif ($action -eq 'Restore') {
        Write-Section 'Restore the original driver'
        if ($s -and $s.Result -eq 'STAGED - RESTART REQUIRED') { Write-Host '  To keep the patch, press Enter. Then restart Windows.' }
        Write-Host '  Keep the card installed until cleanup finishes.'
        Write-Host '  Setup will select the original driver.'
        Write-Host '  After verification, setup will remove the patch files automatically.'
        Write-Host '  This step does not change Test Mode.'
        $question='  Restore the original driver? [Y/N]'
    } else {
        throw 'Unknown action. Close this window.'
    }
    if ($action -in 'Stage','Restore') {
        Write-Section 'Before you continue'
        if ($action -eq 'Stage') {
            Write-Host '  The patched driver can prevent Windows from starting.' -ForegroundColor Yellow
            Write-Host '  Read patcher\RECOVERY.md before you continue.'
        }
        Write-Host '  Setup will try to restart the sound card.'
        Write-Host '  If this fails, setup will ask you to restart Windows.'
        Write-Host '  A sudden loud noise can cause hearing damage.' -ForegroundColor Yellow
        Write-Host ''
        Write-Host '  1. Save your work.'
        Write-Host '  2. Close audio applications.'
        Write-Host '  3. Disconnect headphones, speakers and amplifiers.'
    }
    Write-Host ''
    if ((Read-Host $question) -ine 'y') {
        if ($afterCleanup) { Write-Host '  Cleanup complete. Patch not installed.' }
        else { Write-Host '  Setup did not change the driver.' }
        return
    }
    if ($action -eq 'Stage') {
        if (!(Test-BootReady $s (Get-SecureBootFlag))) {
            Write-Warning 'Secure Boot is on. Setup did not change the driver.'
            return
        }
        $entry=Get-LoaderMode
        $prior=Read-ModeRecord
        if ($entry.Mode -ne 'On') {
            throw 'Test Mode is not confirmed for the next start. Restart and check again before patching.'
        }
        if ($prior -and ($prior.Profile -ne $row.Profile -or $prior.Loader -ne $entry.Loader)) {
            throw 'An unrelated boot change is recorded. Check RECOVERY.md before proceeding.'
        }
        Confirm-SigningTools
    }
    if ($action -eq 'Stage') {
        Invoke-CheckedStage $row $entry.Loader
        return
    }
    if (Invoke-GuidedRestore $row) {
        $verified=Invoke-Engine $row Status
        Show-Cleanup
        Invoke-VerifiedCleanup $rows $row $verified
        [void](Complete-ModeRecovery)
        return
    }
    Write-Host '  Windows must restart before cleanup.' -ForegroundColor Yellow
    if (Complete-ModeRecovery -PendingRestart) { Show-DriverRestart $false }
    else { Show-RecoveryHold }
}


# Launcher entry
$script:restartTimedOut=$script:changeStarted=$script:modeIncomplete=$script:installFailed=$false
$code=0
try {
    if ($CheckOnly) {
        Start-Guide
    } elseif (!$ProtectedSession) {
        if (Test-Administrator) {throw 'Open the launcher normally. For already-elevated recovery see patcher\RECOVERY.md.'}
        Request-Administrator ([bool]$RestoreOnly)
        # Startup handshake only. It says nothing about installation success.
        $code=30
    } else {
        if (!(Test-Administrator)) {throw 'Administrator approval is required.'}
        $task=if ($RestoreOnly) {'Restore'} else {'Setup'}
        Write-Host "  Xonar STX Noise Patcher 1.0.0 - $task" -ForegroundColor Cyan
        Write-Host ''
        Write-Host '  Sudden, very loud noise is still possible.' -ForegroundColor Yellow
        Write-Host '  Setup will not restart Windows automatically.'
        Write-Host '  At a Y/N question, press Enter to select No.'
        Start-Guide
    }
} catch {
    Write-Host ''
    Write-Host '  SETUP STOPPED' -ForegroundColor Red
    Write-Detail $_.Exception.Message
    Write-Host ''
    $code=1
    if ($ProtectedSession -and !$CheckOnly -and !$script:changeStarted) {
        Write-Host '  Setup did not change the driver or Test Mode.'
    }
    if ($ProtectedSession -and !$CheckOnly -and $script:changeStarted) {
        Write-Host '  Read patcher\RECOVERY.md.'
        Write-Host '  Do this before you restart Windows.'
    }
    if (!$script:restartTimedOut -and $ProtectedSession -and !$CheckOnly -and $RestoreOnly -and (Test-Administrator)) {
        try {
            Confirm-Inputs
            if (Read-ModeRecord) {
                Write-Host '  Setup will check Test Mode separately.'
                [void](Complete-ModeRecovery)
            }
        } catch {$script:modeIncomplete=$true;Write-Warning "See RECOVERY.md. $_"}
    }
}
if ($script:modeIncomplete) {$code=2}
elseif ($script:installFailed) {$code=1}
exit $code
