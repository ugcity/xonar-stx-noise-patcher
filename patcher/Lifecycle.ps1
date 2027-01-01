#requires -Version 7.4
param([Parameter(Mandatory)][string]$FixtureFile,[string]$Case='ASUS_STX')
$ErrorActionPreference='Stop'
$code=Get-Content -LiteralPath "$PSScriptRoot\Xonar.ps1" -Raw
$def=$code.Split([string[]]@('# Main'),[System.StringSplitOptions]::None)[0]
if($def.Contains('OpenSubKey')){throw 'unexpected layout'}
. ([scriptblock]::Create($def))
function Reject([scriptblock]$op,[string]$reason){
    try{& $op | Out-Null}catch{if($_.Exception.Message -notmatch $reason){throw};return}
    throw "expected refusal: $reason"
}
function TestStagePrompt {
    function Read-Host($message){
        Require ($message -ceq '  Type "install" to proceed') 'unexpected prompt'
        return $answer
    }
    foreach($answer in 'install','INSTALL',' Install '){ConfirmStage $Case}
    foreach($answer in '',' ','y','no','approve','instal','install more','"install"',"STAGE $Case"){
        Reject {ConfirmStage $Case} 'Refused: cancelled'
    }
}
TestStagePrompt
class KeySim {
    [string]$path='stock'
    [object]$meta=$null
    [hashtable]$backups=@{}
    [string] GetValue($a,$b,$c){return $this.path}
    [object] GetValue($a){if($a -eq 'XonarTrial03'){return $this.meta};return $this.backups[$a]}
    [string] GetValueKind($a){if($a -eq 'ImagePath'){return 'ExpandString'};return 'String'}
    [void] SetValue($a,$b,$c){if($a -eq 'ImagePath'){$this.path=$b}elseif($a -eq 'XonarTrial03'){$this.meta=$b}else{$this.backups[$a]=$b}}
    [void] DeleteValue($a,$b){$this.meta=$null}
    [void] Flush(){}
}
function Read-Host($message){if($message -match 'Type REMOVE ([A-F0-9]{64}) '){return "REMOVE $($Matches[1])"};throw 'unexpected prompt'}
function VerifyBoard($p,$svc){}
function Read-DriverImages {return $script:key.path}
function TestMode{return $true}
function BootUtc{return $fakeBoot}
function Get-CimInstance([Parameter(Position=0)]$ClassName,[Parameter(Position=1)]$Filter){
    if($ClassName -eq 'Win32_SystemDriver'){return [pscustomobject]@{State='Running';PathName=$script:key.path}}
    if($ClassName -eq 'Win32_PnPEntity'){return [pscustomobject]@{Status='OK';ConfigManagerErrorCode=0}}
    throw 'unexpected class'
}
$fx=Get-Content -LiteralPath $FixtureFile -Raw|ConvertFrom-Json
$b=[IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $fx.Uni181a_STX.sys).Path)
$cms=ReadEmbedded $b 0x2aba00
"PASS existing 1825 embedded CMS: $($cms.SignerInfos.Count) signer"
$ref=[IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $fx.$Case.ref).Path)
# Disposable RSA keys stay in memory. No store or external tools.
$rsa=[Security.Cryptography.RSA]::Create(2048)
$request=[Security.Cryptography.X509Certificates.CertificateRequest]::new('CN=RAM fixture',$rsa,[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)
$issued=[datetime]::UtcNow
$expected=SigningExpiry $issued
Require ($expected -eq $issued.AddYears(10)) 'expected ten calendar years'
$leap=[datetime]::new(2028,2,29,12,0,0,[DateTimeKind]::Utc)
Require ((SigningExpiry $leap).ToString('u') -eq '2038-02-28 12:00:00Z') 'leap day expiry'
$cert=$request.CreateSelfSigned([datetimeoffset]$issued.AddMinutes(-10),[datetimeoffset]$expected)
$actualWindow=CertificateWindow $cert
VerifySigningExpiry $actualWindow $expected
Reject { VerifySigningExpiry $actualWindow $issued.AddDays(30) } 'unexpected signing certificate expiry'
$opt=[BitConverter]::ToInt32($ref,60)+24
$dir=$opt+144
# Derive the digest independently by concatenating included ranges.
[byte[]]$joined=[byte[]]::new($ref.Length-12)
[Array]::Copy($ref,$joined,$opt+64)
[Array]::Copy($ref,$opt+68,$joined,$opt+64,76)
[Array]::Copy($ref,$dir+8,$joined,$dir-4,$ref.Length-$dir-8)
$hash=[Security.Cryptography.SHA256]::HashData($joined)
function Fixture($h){
    $w=[System.Formats.Asn1.AsnWriter]::new([System.Formats.Asn1.AsnEncodingRules]::DER)
    [void]$w.PushSequence();[void]$w.PushSequence();$w.WriteObjectIdentifier('1.3.6.1.4.1.311.2.1.15');$w.PopSequence()
    [void]$w.PushSequence();[void]$w.PushSequence();$w.WriteObjectIdentifier('2.16.840.1.101.3.4.2.1');$w.WriteNull();$w.PopSequence()
    $w.WriteOctetString([byte[]]$h);$w.PopSequence();$w.PopSequence()
    $info=[Security.Cryptography.Pkcs.ContentInfo]::new([Security.Cryptography.Oid]::new('1.3.6.1.4.1.311.2.1.4'),$w.Encode())
    $envlope=[Security.Cryptography.Pkcs.SignedCms]::new($info)
    $signer=[Security.Cryptography.Pkcs.CmsSigner]::new($cert)
    $envlope.ComputeSignature($signer,$true)
    $msg=$envlope.Encode()
    $tail=8+8*[int][Math]::Ceiling($msg.Length/8)
    $buf=[byte[]]::new($ref.Length+$tail)
    $ref.CopyTo($buf,0)
    [BitConverter]::GetBytes([int]$ref.Length).CopyTo($buf,$dir)
    [BitConverter]::GetBytes([int]$tail).CopyTo($buf,$dir+4)
    [BitConverter]::GetBytes([int]$tail).CopyTo($buf,$ref.Length)
    [BitConverter]::GetBytes(0x20200).CopyTo($buf,$ref.Length+4)
    $msg.CopyTo($buf,$ref.Length+8)
    return ,$buf
}
$ok=Fixture $hash
AssertImage $ref $ok $cert
Reject {AssertImage $ref $ok $cms.SignerInfos[0].Certificate} 'unexpected signer'
$bad=$ok.Clone();$bad[0x23578]=$bad[0x23578] -bxor 1
Reject {AssertImage $ref $bad $cert} 'differs'
$bad=$ok.Clone();$bad[-32]=$bad[-32] -bxor 1
Reject {AssertImage $ref $bad $cert} 'CheckSignature'
$hash[0]=$hash[0] -bxor 1
Reject {AssertImage $ref (Fixture $hash) $cert} 'incorrect signed image digest'
$savedThumb=$cert.Thumbprint; $cert.Dispose();$rsa.Dispose()
'PASS RAM fixture, wrong signer, altered text, altered CMS, valid signature on wrong digest'
$folderPath=(New-Item -ItemType Directory -Path "$env:TEMP\XonarState-$([guid]::NewGuid())").FullName
$pending="$folderPath\pending.sys";$dest="$folderPath\trial.sys";$stock='stock';$alt='trial'
$original=(Resolve-Path -LiteralPath $fx.$Case.sys).Path
$p=$profiles.$Case
$name=$Case
function Test-ReloadCycle {
    function Get-BoardInstance {return 'mock'}
    function Read-DriverImages {if($sim.unavailable){throw 'No inventory'};return $sim.images}
    function Start-Sleep {}
    function Restart-Board($id) {
        Require ($id -eq 'mock') 'wrong instance'
        $sim.calls++
        if($sim.fail){throw 'PnP refused'}
        $sim.images=$sim.next
    }
    $sim=@{unavailable=$false;images=$stock;next=$alt;calls=0;fail=$true}
    $svc='mock'
    $profileName=$name
    $source=$original
    $argsForBoard=@($key,$rec,$p,$name,$svc,$stock,$alt,$source,$dest,$pending)
    Reject {Invoke-BoardReload $true @argsForBoard} 'PnP refused'
    $fakeBoot=[DateTime]::UtcNow.AddHours(1)
    Require ((ReportStatus $key $rec $p $name $svc $stock $alt $source $dest $pending).Result -notlike 'TRIAL*') 'clock alone accepted'
    $fakeBoot=[DateTime]::UtcNow.AddHours(-1)
    $sim.fail=$false
    $sim.next=@($stock,$alt)
    Reject {Invoke-BoardReload $true @argsForBoard} 'did not confirm the new driver'
    $sim.images='wrong'
    Reject {Invoke-BoardReload $true @argsForBoard} 'could not identify the driver'
    Require ($sim.calls -eq 2) 'unsafe restart attempt'
    $sim.images=$stock
    $sim.next=$alt
    Invoke-BoardReload $true @argsForBoard
    $rec=TrialRecord $key $name
    $status=ReportStatus $key $rec $p $name $svc $stock $alt $source $dest $pending
    Require ($status.LiveVerified -and $status.Result -eq 'TRIAL VERIFIED AFTER DEVICE RELOAD') 'trial reload'
    RestoreTrial $key $rec $stock $alt $source $p
    Reject {CleanTrial $key $rec $stock $source $p $pending $dest $fakeBoot $alt 'mock' $name} 'restart after Restore'
    $sim.next=$stock
    if($phase -eq 'alreadyStock'){$sim.images=$stock}
    $calls=$sim.calls
    Invoke-BoardReload $false $key $rec $p $name $svc $stock $alt $source $dest $pending
    $rec=TrialRecord $key $name
    Require ($sim.calls -eq ($calls+[int]($phase -ne 'alreadyStock'))) 'unnecessary restart'
    $sim.unavailable=$true
    Require ((ReportStatus $key $rec $p $name $svc $stock $alt $source $dest $pending).ImageState -eq 'Unavailable') 'inventory error'
    Reject {CleanTrial $key $rec $stock $source $p $pending $dest $fakeBoot $alt 'mock' $name} 'in memory'
    $sim.unavailable=$false
    $sim.images=@($stock,$alt)
    foreach($boundary in $fakeBoot,[datetime]::UtcNow.AddHours(1)){
        Reject {CleanTrial $key $rec $stock $source $p $pending $dest $boundary $alt 'mock' $name} 'in memory'
    }
    $sim.images=$stock
    CleanTrial $key $rec $stock $source $p $pending $dest $fakeBoot $alt 'mock' $name
    Require (!$key.meta -and !(Test-Path $dest)) 'live cleanup failed'
    if($phase -eq 'reload'){'PASS simulated install and restore reload, failure fallback and cleanup guard'}
}
class StuckProcess {
    [int]$calls
    [bool] WaitForExit([int]$ms){if($ms -ne 30000){throw 'wait changed'};$this.calls++;return $false}
}
function Test-TimeoutAndRepair {
    function Get-BoardInstance {return 'mock'}
    function Restart-Board($id){Wait-BoardRestart $proc}
    function Read-DriverImages {if($sim.denied){throw 'denied'};return $sim.image}
    function Read-Host($prompt){Require ($prompt -like '*Type REPAIR*') 'unexpected question';return $reply}
    $sim=@{image=$stock;denied=$true}
    Reject {Require-Inventory $stock $alt} 'Run as administrator'
    $sim.denied=$false
    $sim.image=$alt
    Reject {Require-Inventory $stock $alt} 'cannot confirm the original driver'
    $sim.image=$stock
    Require-Inventory $stock $alt
    $params=@($key,$name,$p,'mock',$stock,$alt,$original,$pending,$dest)
    WriteNew $dest $ok
    foreach($install in $true,$false){
        $proc=[StuckProcess]::new()
        $key.path=$alt
        $rec=[pscustomobject]@{profile=$name;release='0.3.0-rc17';unsignedTarget=$p.target;thumb=$savedThumb;hash=(Digest $ok);stageUtc=[datetime]::UtcNow.ToString('o');expires=$actualWindow.Until.ToString('o');restoreUtc=$null}
        SaveRecord $key $rec
        if(!$install){RestoreTrial $key $rec $stock $alt $original $p;$sim.image=$alt}
        Reject {Invoke-BoardReload $install $key $rec $p $name 'mock' $stock $alt $original $dest $pending} '90 seconds'
        $record=TrialRecord $key $name
        Require ($record.restartTimeoutUtc -and $record.restoreUtc -and $key.path -eq $stock -and $proc.calls -eq 3 -and (FileDigest $dest) -eq $rec.hash) 'timeout state'
    }
    Reject {RepairRecord @params} 'not damaged'
    function Test-FailedRevert {
        function RestoreOriginal {throw 'simulated path error'}
        $sim.image=$stock
        $proc=[StuckProcess]::new()
        $key.path=$alt
        $damaged=$record.PSObject.Copy()
        $damaged.PSObject.Properties.Remove('restartTimeoutUtc')
        $damaged.restoreUtc=$null
        SaveRecord $key $damaged
        Reject {Invoke-BoardReload $true $key $damaged $p $name 'mock' $stock $alt $original $dest $pending} 'Recovery failed'
        $saved=TrialRecord $key $name
        Reject {Invoke-BoardReload $false $key $saved $p $name 'mock' $stock $alt $original $dest $pending} 'Restart Windows'
        Require ($proc.calls -eq 3) 'second device restart after failed recovery'
    }
    Test-FailedRevert
    foreach($field in 'profile','hash','thumb','release','unsignedTarget','stageUtc','expires','restoreUtc'){
        $damaged=$record.PSObject.Copy()
        $damaged.PSObject.Properties.Remove($field)
        Require (!(Test-RecordShape $damaged)) "missing field $field"
    }
    foreach($field in 'stageUtc','expires','restoreUtc'){
        $damaged=$record.PSObject.Copy()
        $damaged.$field='not a date'
        Require (!(Test-RecordShape $damaged)) "invalid date $field"
    }
    foreach($broken in '{','{}',(@{profile=$name;hash='bad'}|ConvertTo-Json)){
        if(!(Test-Path $dest)){WriteNew $dest $ok}
        $key.path=$alt
        $key.meta=$broken
        $sim.image=$alt
        RestoreTrial $key (ReadForRestore $key $name $stock $alt) $stock $alt $original $p
        Reject {RepairRecord @params} 'in memory'
        $sim.image=$stock
        $reply=''
        Reject {RepairRecord @params} 'cancelled'
        Require ($key.meta -ceq $broken -and (FileDigest $dest) -eq (Digest $ok)) 'cancelled repair modified state'
        $reply='REPAIR'
        RepairRecord @params
        Require ($key.backups.ContainsValue($broken) -and !$key.meta -and !(Test-Path $dest)) 'repair backup or cleanup failed'
        Require ((ReportStatus $key $null $p $name 'mock' $stock $alt $original $dest $pending).Result -eq 'STOCK CONFIGURED') 'stock verification failed'
    }
    $damaged=$record.PSObject.Copy()
    $damaged.PSObject.Properties.Remove('stageUtc')
    $key.meta=$damaged | ConvertTo-Json -Compress
    $fakeBoot=[datetime]::UtcNow.AddHours(-1)
    Reject {RepairRecord @params} 'Restart Windows'
    $fakeBoot=[datetime]::UtcNow.AddHours(1)
    RepairRecord @params
    Require (!$key.meta -and !(Test-Path $dest)) 'record-only repair after file deletion'
    $key.meta='{'
    WriteNew $dest ([byte[]](1,2,3))
    Reject {RepairRecord @params} 'certificate bounds'
    Require ((Test-Path $dest) -and $key.meta -eq '{') 'unknown file touched'
    Remove-Item -LiteralPath $dest
    'PASS bounded device restart on install and restore, confirmed damaged record repair'
}
$key=[KeySim]::new()
$fakeBoot=[datetime]::UtcNow.AddHours(-1)
Test-TimeoutAndRepair
foreach($phase in 'alreadyStock','reload','empty','partial','signed','recorded','published','staged','missing','mismatch'){
    $key=[KeySim]::new()
    $fakeBoot=[DateTime]::UtcNow.AddHours(-1)
    $rec=[pscustomobject]@{profile=$name;release=$releaseId;unsignedTarget=$p.target;thumb=$savedThumb;hash=(Digest $ok);stageUtc=[DateTime]::UtcNow.ToString('o');expires=$actualWindow.Until.ToString('o');restoreUtc=$null}
    if($phase -eq 'partial'){WriteNew $pending ([byte[]](0,1))}
    if($phase -in 'signed','recorded','staged','reload','alreadyStock'){WriteNew $pending $ok}
    if($phase -in 'recorded','published','missing','mismatch'){SaveRecord $key $rec}
    if($phase -eq 'published'){WriteNew $dest $ok}
    if($phase -eq 'mismatch'){
        WriteNew $dest ([byte[]](1,2))
        $rec.restoreUtc=[DateTime]::UtcNow.AddDays(-1).ToString('o')
        Reject {CleanTrial $key $rec $stock $original $p $pending $dest $fakeBoot $alt 'mock' $name} 'unexpected trial hash'
        Require ([IO.File]::Exists($dest)) 'unrelated file removed'
        Remove-Item -LiteralPath $dest
    }
    if($phase -in 'staged','reload','alreadyStock'){
        StartPreparation $key $name $p $stock
        PublishTrial $key $rec $pending $dest $stock $alt
        $rec=TrialRecord $key $name
        if($phase -in 'reload','alreadyStock'){Test-ReloadCycle;continue}
        Reject {TrialRecord $key 'other'} 'Different trial'
        $status=ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending
        Require ($status.Result -like 'STAGED*') 'pre-reboot'
        $fakeBoot=[DateTime]::UtcNow.AddMinutes(1)
        $status=ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending
        Require ($status.Result -like 'TRIAL CONSISTENT*') 'post-reboot'
        Require ($status.TrialIdentityOK -and $status.Release -ceq '1.0.0' -and
            $status.RecordedRelease -ceq $status.Release -and $status.RecordedUnsignedTarget -eq $p.target -and
            $status.UnsignedTarget -eq $p.target) 'identity missing'
        Require ($status.ExpiryUtc -eq $actualWindow.Until) 'signed expiry changed in status'
        Require (Test-RecordShape $rec) 'Stable installation record rejected'
        $rec.release='0.3.0-rc18'
        Require (ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending).TrialIdentityOK 'Previous release recovery rejected'
        $rec.release='0.3.0-rc12'
        $oldExpiry=$issued.AddDays(30)
        $rec.expires=$oldExpiry.ToString('o')
        $oldStatus=ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending
        Require ($oldStatus.TrialIdentityOK -and $oldStatus.ExpiryUtc -eq $oldExpiry) 'RC12 record changed during verification'
        $rec.expires=$actualWindow.Until.ToString('o')
        $rec.release='0.3.0-rc16'
        Require (ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending).TrialIdentityOK 'RC16 matching recovery rejected'
        $rec.release='0.3.0-rc8'
        Require (ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending).TrialIdentityOK 'RC8 matching recovery rejected'
        $rec.release=$releaseId
        foreach($fault in 'legacy','version','hash'){
            $other=TrialRecord $key $name
            switch($fault){
                legacy {$other.PSObject.Properties.Remove('release');$other.PSObject.Properties.Remove('unsignedTarget')}
                version {$other.release='0.3.0-rc7'}
                hash {$other.unsignedTarget='0'*64}
            }
            $otherKey=[KeySim]::new()
            $otherKey.path=$alt
            SaveRecord $otherKey $other
            $other=ReadForRestore $otherKey $name $stock $alt
            $report=ReportStatus $otherKey $other $p $name 'mock' $stock $alt $original $dest $pending
            Require (!$report.TrialIdentityOK -and !$report.CandidateOK -and $report.Result -like 'UNKNOWN*') 'identity mismatch accepted'
            RestoreTrial $otherKey $other $stock $alt $original $p
            Require ($otherKey.path -eq $stock) 'identity mismatch blocked restore'
        }
        $save=$rec.thumb
        $rec.thumb='0'*40
        $wrong=ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending
        Require (!$wrong.CandidateOK -and $wrong.Result -like 'INCOMPLETE*') 'wrong signer accepted'
        $rec.thumb=$save
        $rec.expires=[DateTime]::UtcNow.AddDays(-1).ToString('o')
        $expired=ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending
        Require ($expired.Result -like 'CERTIFICATE EXPIRED*') 'missing expiry warning'
        RestoreTrial $key $rec $stock $alt $original $p
        Reject {CleanTrial $key $rec $stock $original $p $pending $dest ([datetime]::UtcNow.AddMinutes(-1)) $alt 'mock' $name} 'restart'
        $fakeBoot=[DateTime]::UtcNow.AddMinutes(3)
        $restored=ReportStatus $key $rec $p $name 'mock' $stock $alt $original $dest $pending
        Require ($restored.Result -eq 'STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT') 'expiry obscured restored stock'
    }
    if($phase -in 'partial','signed','published'){
        $headline=(ReportStatus $key (TrialRecord $key $name) $p $name 'mock' $stock $alt $original $dest $pending).Result
        Require ($headline -like '*LEFTOVERS PRESENT*') 'missing leftover warning'
    }
    if($key.meta -and $phase -ne 'staged'){
        $current=ReadForRestore $key $name $stock $alt
        Reject {CleanTrial $key $current $stock $original $p $pending $dest $fakeBoot $alt 'mock' $name} 'run Restore'
        RestoreTrial $key $current $stock $alt $original $p
        Reject {CleanTrial $key $current $stock $original $p $pending $dest $fakeBoot $alt 'mock' $name} 'restart after'
        $fakeBoot=[DateTime]::UtcNow.AddHours(1)
    }
    CleanTrial $key (TrialRecord $key $name) $stock $original $p $pending $dest $fakeBoot $alt 'mock' $name
    Require (!$key.meta -and !(Test-Path $pending) -and !(Test-Path $dest)) 'failed cleanup'
    "PASS mock state $phase"
}
function Get-ChildItem($LiteralPath,$ErrorAction) {
    if ($LiteralPath -eq $orphanStore) { [pscustomobject]@{Subject=$orphanSubject;Thumbprint='MOCK'} }
}
$key=[KeySim]::new()
StartPreparation $key $name $p $stock
Reject {ReadForRestore $key $name $stock $alt} 'CancelPreparation'
$orphanSubject=(TrialRecord $key $name).subject
foreach($orphanStore in 'Cert:\LocalMachine\My','Cert:\LocalMachine\CA','Cert:\CurrentUser\CA'){
    Reject {CancelPreparation $key $name $p $stock $original $dest $pending $false} 'Journal retained'
    Require ((TrialRecord $key $name).subject -eq $orphanSubject) 'temporary identity lost'
}
$orphanStore=''
CancelPreparation $key $name $p $stock $original $dest $pending $false
foreach($interruption in 'beforeWrite','unsigned','partial','signed'){
    $key=[KeySim]::new()
    StartPreparation $key $name $p $stock
    if($interruption -eq 'unsigned'){WriteNew $pending (MakeCopy $p ([IO.File]::ReadAllBytes($original)))}
    if($interruption -eq 'signed'){WriteNew $pending $ok}
    if($interruption -eq 'partial'){WriteNew $pending ([byte[]](1,2))}
    try{CancelPreparation $key $name $p $stock $original $dest $pending $false}
    catch{
        if($interruption -notin 'partial','signed' -or $_.Exception.Message -notmatch 'Unverified pending'){throw}
        Require ([IO.File]::Exists($pending) -and $key.meta) 'unknown file lost'
        CancelPreparation $key $name $p $stock $original $dest $pending $true
    }
    Require (!$key.meta -and !(Test-Path $pending) -and $key.path -eq $stock) 'preparation rollback failed'
}
# RC9 could sign successfully and then fail both installation and cleanup on
# the same date check. Only recovery of the exact pending copy can ignore age.
function Test-InterruptedDates {
    $rsa=[Security.Cryptography.RSA]::Create(2048)
    try {
        foreach($caseName in 'expired','future','generalized'){
            $key=[KeySim]::new()
            StartPreparation $key $name $p $stock
            $journal=TrialRecord $key $name
            $journal.release='0.3.0-rc9'
            SaveRecord $key $journal
            $request=[Security.Cryptography.X509Certificates.CertificateRequest]::new($journal.subject,$rsa,[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)
            $when=switch($caseName){
                expired {[datetimeoffset]::UtcNow.AddDays(-2)}
                future {[datetimeoffset]::UtcNow.AddHours(1)}
                generalized {[datetimeoffset]::Parse('2051-01-01T00:00:00Z')}
            }
            $cert=$request.CreateSelfSigned($when,$when.AddDays(1))
            try {
                $window=CertificateWindow $cert
                Require ($window.From.Kind -eq 'Utc' -and $window.From.ToString('u') -eq $when.UtcDateTime.ToString('u') -and $window.Until.ToString('u') -eq $when.AddDays(1).UtcDateTime.ToString('u')) 'UTC validity decoding'
                $signed=Fixture ([Security.Cryptography.SHA256]::HashData($joined))
                $reason=if($caseName -eq 'expired'){'expired'}else{'not yet valid'}
                Reject { AssertImage $ref $signed $cert } $reason
                WriteNew $pending $signed
                $journal.subject="CN=Xonar local trial $([guid]::NewGuid())"
                SaveRecord $key $journal
                Reject {CancelPreparation $key $name $p $stock $original $dest $pending $false} 'Unverified pending'
                Require ([IO.File]::Exists($pending) -and $key.meta) 'wrong pending identity removed'
                $journal.subject=$cert.Subject
                SaveRecord $key $journal
                CancelPreparation $key $name $p $stock $original $dest $pending $false
                Require (!$key.meta -and !(Test-Path $pending) -and $key.path -eq $stock) 'RC9 recovery failed'
            } finally { $cert.Dispose() }
        }
    } finally { $rsa.Dispose() }
}
Test-InterruptedDates
Remove-Item -LiteralPath $folderPath


foreach($broken in @('{','{}',('{"profile":"'+$Case+'","hash":"bad"}'))){
    $key=[KeySim]::new();$key.path=$alt;$key.meta=$broken
    $record=ReadForRestore $key $name $stock $alt
    RestoreTrial $key $record $stock $alt $original $p
    Require ($key.path -eq $stock -and $key.meta -eq $broken) 'damaged record blocked recovery'
    $key.path='other'
    Reject {ReadForRestore $key $name $stock $alt} 'unrecognized service path'
}
'PASS damaged record recovery, unknown path refused'
