#requires -Version 7.4
param([Parameter(Mandatory)][string]$FixtureFile)
$ErrorActionPreference='Stop'
$dir=New-Item -ItemType Directory -Path "$env:TEMP\XonarPairs-$([guid]::NewGuid())"
$scriptFile=Join-Path $dir.FullName 'Xonar.ps1'
Copy-Item -LiteralPath "$PSScriptRoot\Xonar.ps1" -Destination $scriptFile
$code=Get-Content -LiteralPath $scriptFile -Raw
$definition=$code.Split([string[]]@('# Main'),[System.StringSplitOptions]::None)[0]
if($definition.Contains('OpenSubKey')){throw 'unexpected layout'}
. ([scriptblock]::Create($definition))
class MockKey {
    [string]$path
    [string] GetValue($a,$b,$c){return $this.path}
    [string] GetValueKind($a){return 'ExpandString'}
    [void] SetValue($a,$b,$c){if($a -ne 'ImagePath'){throw 'wrong field'};$this.path=$b}
}
function Reject([scriptblock]$action,[string]$pattern){
    try{& $action | Out-Null}catch{if($_.Exception.Message -notmatch $pattern){throw};return}
    throw "missed rejection $pattern"
}
$fixtures=Get-Content -LiteralPath $FixtureFile -Raw | ConvertFrom-Json
foreach($name in $profiles.PSObject.Properties.Name){
    $pkg,$model=$name.Split('_')
    $p=$profiles.$name
    $f=$fixtures.$name
    $src=(Resolve-Path -LiteralPath $f.sys).Path
    $params=@{Card=$model;Package=$pkg;DriverFile=$src;InfFile=$f.inf}
    $other=$pkg+'_'+$(if($model -eq 'STX'){'STXII'}else{'STX'})
    $argsBad=$params.Clone();$argsBad.InfFile=$fixtures.$other.inf
    Reject {& $scriptFile @argsBad} 'INF does not match'
    $argsBad=$params.Clone();$argsBad.DriverFile=if($pkg -eq 'Uni181a'){$fixtures.ASUS_STX.sys}else{$fixtures.Uni181a_STX.sys}
    Reject {& $scriptFile @argsBad} 'unrecognized driver'
    foreach($op in 'Status','Restore','Stage','Clean'){Reject {& $scriptFile @params -Action $op} 'offline only'}
    $resultFile=Join-Path $dir.FullName "$name-unsigned.sys"
    & $scriptFile @params -Action Check
    Require (!(Test-Path $resultFile)) 'Check wrote file'
    & $scriptFile @params -Action Build
    Require ((Get-FileHash $resultFile).Hash -eq (Get-FileHash $f.ref).Hash) 'wrong product'
    Reject {& $scriptFile @params -Action Build} 'CreateNew|already exists|Create|Open'
    Require ((Get-FileHash $resultFile).Hash -eq $p.target) 'output changed'
    $data=[IO.File]::ReadAllBytes($src)
    $bad=$data.Clone();$i=if($pkg -eq 'Uni181a'){0x1b2a9b}else{0x23578}
    $bad[$i]=$bad[$i] -bxor 1
    Reject {MakeCopy $p $bad} 'unrecognized driver binary'
    $fake=$p | ConvertTo-Json -Depth 6 | ConvertFrom-Json
    $fake.source=Digest $bad
    Reject {MakeCopy $fake $bad} 'original bytes'
    # Validate the channel-gain instruction independently of profile offsets.
    $gainOffset=switch ($p.version) {
        '8.1.8.1823' {0x28087}
        '8.1.11.5'  {0x280d7}
        '7.0.11.5'  {0x280d7}
        '10.0.8.1825' {0xfec7}
        default {throw 'unmapped mixer'}
    }
    $product=[IO.File]::ReadAllBytes($resultFile)
    Require ([Convert]::ToHexString($data,$gainOffset,6) -eq 'C7000000803F') 'unity initializer missing'
    Require ([Convert]::ToHexString($product,$gainOffset,6) -eq 'C70000000000') 'zero initializer missing'
    $bad=$data.Clone()
    $bad[$gainOffset+5]=0
    Reject {MakeCopy $p $bad} 'unrecognized driver binary'
    $fake.source=Digest $bad
    Reject {MakeCopy $fake $bad} 'original bytes'
    $id="PCI\VEN_13F6&DEV_8788&SUBSYS_$($p.chip)&REV_00\test"
    MatchDevice $p $id $p.version 'ASUSTeK' $p.inf
    Reject {MatchDevice $profiles.$other $id $p.version 'ASUSTeK' $p.inf} 'card mismatch'
    Reject {MatchDevice $p ($id.Replace($p.chip,'835D1043')) $p.version 'ASUSTeK' $p.inf} 'card mismatch'
    Reject {MatchDevice $p $id '0' 'ASUSTeK' $p.inf} 'package version'
    $key=[MockKey]::new()
    $stock="\SystemRoot\system32\drivers\$($p.file).sys"
    $alt="\SystemRoot\system32\drivers\$($p.file)-$($p.suffix).sys"
    $key.path='unrelated'
    Reject {RestoreOriginal $key $stock $alt $src $p} 'service changed'
    $key.path=$stock
    SwitchPath $key $stock $alt
    Require ($key.path -eq $alt) 'path'
    Reject {RestoreOriginal $key $stock $alt $resultFile $p} 'stock file changed'
    RestoreOriginal $key $stock $alt $src $p
    RestoreOriginal $key $stock $alt $src $p
    Require ($key.path -eq $stock -and (Get-FileHash -LiteralPath $src).Hash -eq $p.source) 'rollback'
    Write-Output "PASS $name file pair, negative checks, mock path switch, repeated rollback, original preserved"
    Remove-Item -LiteralPath $resultFile
}
Remove-Item -LiteralPath $scriptFile
Remove-Item -LiteralPath $dir.FullName
