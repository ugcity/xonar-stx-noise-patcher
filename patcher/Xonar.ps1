#requires -Version 7.4
# STX timing patch 1.0.0. No boot setting changes. No automatic Windows restart.
[CmdletBinding()]
param([ValidateSet('Check','Build','Status','Stage','Restore','Clean','CancelPreparation','ReloadTrial','ReloadStock','RepairRecord')][string]$Action='Check',
      [ValidateSet('STX','STXII')][string]$Card='STX',
      [ValidateSet('ASUS','Uni180a','Uni180b','Uni181a')][string]$Package='ASUS',
      [string]$DriverFile,[string]$InfFile)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$releaseId='1.0.0'
$profiles=ConvertFrom-Json @'
{
  "ASUS_STX": {
    "chip": "835C1043",
    "inf": "e4a1eb14353bfd811a360fc258dcc6df51359475abc43fbb10df0eda3987cc20",
    "file": "cmudaxp",
    "version": "8.1.8.1823",
    "service": "cmudaxp",
    "suffix": "ASUS_STX-trial03",
    "length": 2735616,
    "base": 2735616,
    "source": "29f539a3ce770d9b719fcdf055fccd46353fc2a3752dcae95f3c171cb40d1a44",
    "target": "4836a5eb7c1483fb758e7e4a68b1ba440af390183e31c865977d99dd8f215f12",
    "edits": [
      {
        "offset": 278,
        "old": "0d",
        "new": "0e"
      },
      {
        "offset": 301,
        "old": "f4",
        "new": "f6"
      },
      {
        "offset": 353,
        "old": "e0",
        "new": "f0"
      },
      {
        "offset": 360,
        "old": "1775",
        "new": "42b1"
      },
      {
        "offset": 436,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 784,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 1056,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e737478666978008800000000e032000002000000be29"
      },
      {
        "offset": 1092,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 144760,
        "old": "e89b030000",
        "new": "e883a03000"
      },
      {
        "offset": 2421433,
        "old": "00000000000000000000",
        "new": "e032007ae0320080e032"
      },
      {
        "offset": 163975,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fd9c756580fb1675604c8b542458488d050626ffff4c3bd07418488d05d025ffff4c3bd0740c488d05ad25ffff4c3bd07537f744242000020000742d440f20c083f801772448c7442420f0d8ffff4c8d44242033c933d2ff15bcbfeaff85c0740d488bceba01000000e8a362cfff4883c428c3cccccccccccc0105020005320102"
  },
  "ASUS_STXII": {
    "chip": "85F41043",
    "inf": "38d677d7978a42a4c07cfd1e56b7d89ea01bbc101282022f6c85e65bf4995c60",
    "file": "STXII",
    "version": "8.1.11.5",
    "service": "STXIIService",
    "suffix": "ASUS_STXII-trial03",
    "length": 2736640,
    "base": 2736640,
    "source": "2b041f4cdc07776f6104b749985e5fdb30f29c506a30b3306f102e82380a8a3e",
    "target": "bcb4d121dfd9587e435103fade59869fbe9db1254be2f9c43e2a212ddff99a21",
    "edits": [
      {
        "offset": 278,
        "old": "0d",
        "new": "0e"
      },
      {
        "offset": 301,
        "old": "f8",
        "new": "fa"
      },
      {
        "offset": 353,
        "old": "e0",
        "new": "f0"
      },
      {
        "offset": 360,
        "old": "dc6d2a00",
        "new": "c1b12a00"
      },
      {
        "offset": 436,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 784,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 1056,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e737478666978008800000000e032000002000000c229"
      },
      {
        "offset": 1092,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 144760,
        "old": "e89b030000",
        "new": "e883a03000"
      },
      {
        "offset": 2422457,
        "old": "00000000000000000000",
        "new": "e032007ae0320080e032"
      },
      {
        "offset": 164055,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fd9c756580fb1675604c8b542458488d054427ffff4c3bd07418488d050e27ffff4c3bd0740c488d05eb26ffff4c3bd07537f744242000020000742d440f20c083f801772448c7442420f0d8ffff4c8d44242033c933d2ff15bcbfeaff85c0740d488bceba01000000e8a362cfff4883c428c3cccccccccccc0105020005320102"
  },
  "Uni180a_STX": {
    "chip": "835C1043",
    "inf": "e4a1eb14353bfd811a360fc258dcc6df51359475abc43fbb10df0eda3987cc20",
    "file": "cmudaxp",
    "version": "8.1.8.1823",
    "service": "cmudaxp",
    "suffix": "Uni180a_STX-trial03",
    "length": 2735616,
    "base": 2735616,
    "source": "29f539a3ce770d9b719fcdf055fccd46353fc2a3752dcae95f3c171cb40d1a44",
    "target": "4836a5eb7c1483fb758e7e4a68b1ba440af390183e31c865977d99dd8f215f12",
    "edits": [
      {
        "offset": 278,
        "old": "0d",
        "new": "0e"
      },
      {
        "offset": 301,
        "old": "f4",
        "new": "f6"
      },
      {
        "offset": 353,
        "old": "e0",
        "new": "f0"
      },
      {
        "offset": 360,
        "old": "1775",
        "new": "42b1"
      },
      {
        "offset": 436,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 784,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 1056,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e737478666978008800000000e032000002000000be29"
      },
      {
        "offset": 1092,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 144760,
        "old": "e89b030000",
        "new": "e883a03000"
      },
      {
        "offset": 2421433,
        "old": "00000000000000000000",
        "new": "e032007ae0320080e032"
      },
      {
        "offset": 163975,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fd9c756580fb1675604c8b542458488d050626ffff4c3bd07418488d05d025ffff4c3bd0740c488d05ad25ffff4c3bd07537f744242000020000742d440f20c083f801772448c7442420f0d8ffff4c8d44242033c933d2ff15bcbfeaff85c0740d488bceba01000000e8a362cfff4883c428c3cccccccccccc0105020005320102"
  },
  "Uni180a_STXII": {
    "chip": "85F41043",
    "inf": "1443ca9e70235edaf21afea04aa24f6c61dd5780994e7f136c5ea260c5258dd3",
    "file": "cmudaxp",
    "version": "8.1.8.1823",
    "service": "cmudaxp",
    "suffix": "Uni180a_STXII-trial03",
    "length": 2735616,
    "base": 2735616,
    "source": "29f539a3ce770d9b719fcdf055fccd46353fc2a3752dcae95f3c171cb40d1a44",
    "target": "4836a5eb7c1483fb758e7e4a68b1ba440af390183e31c865977d99dd8f215f12",
    "edits": [
      {
        "offset": 278,
        "old": "0d",
        "new": "0e"
      },
      {
        "offset": 301,
        "old": "f4",
        "new": "f6"
      },
      {
        "offset": 353,
        "old": "e0",
        "new": "f0"
      },
      {
        "offset": 360,
        "old": "17752a00",
        "new": "42b12a00"
      },
      {
        "offset": 436,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 784,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 1056,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e737478666978008800000000e032000002000000be29"
      },
      {
        "offset": 1092,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 144760,
        "old": "e89b030000",
        "new": "e883a03000"
      },
      {
        "offset": 2421433,
        "old": "00000000000000000000",
        "new": "e032007ae0320080e032"
      },
      {
        "offset": 163975,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fd9c756580fb1675604c8b542458488d050626ffff4c3bd07418488d05d025ffff4c3bd0740c488d05ad25ffff4c3bd07537f744242000020000742d440f20c083f801772448c7442420f0d8ffff4c8d44242033c933d2ff15bcbfeaff85c0740d488bceba01000000e8a362cfff4883c428c3cccccccccccc0105020005320102"
  },
  "Uni180b_STX": {
    "chip": "835C1043",
    "inf": "54543b05bf9e560ef8d06de220a42adcbced23d518f3a95f22cf458c2a8fb5f1",
    "file": "STXII",
    "version": "7.0.11.5",
    "service": "cmudaxp",
    "suffix": "Uni180b_STX-trial03",
    "length": 2736640,
    "base": 2736640,
    "source": "2b041f4cdc07776f6104b749985e5fdb30f29c506a30b3306f102e82380a8a3e",
    "target": "bcb4d121dfd9587e435103fade59869fbe9db1254be2f9c43e2a212ddff99a21",
    "edits": [
      {
        "offset": 278,
        "old": "0d",
        "new": "0e"
      },
      {
        "offset": 301,
        "old": "f8",
        "new": "fa"
      },
      {
        "offset": 353,
        "old": "e0",
        "new": "f0"
      },
      {
        "offset": 360,
        "old": "dc6d2a00",
        "new": "c1b12a00"
      },
      {
        "offset": 436,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 784,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 1056,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e737478666978008800000000e032000002000000c229"
      },
      {
        "offset": 1092,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 144760,
        "old": "e89b030000",
        "new": "e883a03000"
      },
      {
        "offset": 2422457,
        "old": "00000000000000000000",
        "new": "e032007ae0320080e032"
      },
      {
        "offset": 164055,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fd9c756580fb1675604c8b542458488d054427ffff4c3bd07418488d050e27ffff4c3bd0740c488d05eb26ffff4c3bd07537f744242000020000742d440f20c083f801772448c7442420f0d8ffff4c8d44242033c933d2ff15bcbfeaff85c0740d488bceba01000000e8a362cfff4883c428c3cccccccccccc0105020005320102"
  },
  "Uni180b_STXII": {
    "chip": "85F41043",
    "inf": "53ef783610a573d6fa8d321bcf65cc940921924037f15854c6a7c71685246dc1",
    "file": "STXII",
    "version": "7.0.11.5",
    "service": "STXIIService",
    "suffix": "Uni180b_STXII-trial03",
    "length": 2736640,
    "base": 2736640,
    "source": "2b041f4cdc07776f6104b749985e5fdb30f29c506a30b3306f102e82380a8a3e",
    "target": "bcb4d121dfd9587e435103fade59869fbe9db1254be2f9c43e2a212ddff99a21",
    "edits": [
      {
        "offset": 278,
        "old": "0d",
        "new": "0e"
      },
      {
        "offset": 301,
        "old": "f8",
        "new": "fa"
      },
      {
        "offset": 353,
        "old": "e0",
        "new": "f0"
      },
      {
        "offset": 360,
        "old": "dc6d2a00",
        "new": "c1b12a00"
      },
      {
        "offset": 436,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 784,
        "old": "b8",
        "new": "c4"
      },
      {
        "offset": 1056,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e737478666978008800000000e032000002000000c229"
      },
      {
        "offset": 1092,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 144760,
        "old": "e89b030000",
        "new": "e883a03000"
      },
      {
        "offset": 2422457,
        "old": "00000000000000000000",
        "new": "e032007ae0320080e032"
      },
      {
        "offset": 164055,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fd9c756580fb1675604c8b542458488d054427ffff4c3bd07418488d050e27ffff4c3bd0740c488d05eb26ffff4c3bd07537f744242000020000742d440f20c083f801772448c7442420f0d8ffff4c8d44242033c933d2ff15bcbfeaff85c0740d488bceba01000000e8a362cfff4883c428c3cccccccccccc0105020005320102"
  },
  "Uni181a_STX": {
    "chip": "835C1043",
    "inf": "bf0d1d044f8ea123339b815112d9f296df046c72c5d8192aff75c4ee389bd445",
    "file": "cmudaxp",
    "version": "10.0.8.1825",
    "service": "cmudaxp",
    "suffix": "Uni181a_STX-trial03",
    "length": 2818168,
    "base": 2800128,
    "source": "4f6fe36df207268a074cfece9b7e9d480f87175fa439f8c7b769fd9d796455d0",
    "target": "32faee516e241e1ba59b4b13bb9426e231c57cca21561b59916261b454f3cea6",
    "edits": [
      {
        "offset": 286,
        "old": "0e",
        "new": "0f"
      },
      {
        "offset": 309,
        "old": "c8",
        "new": "ca"
      },
      {
        "offset": 361,
        "old": "d0",
        "new": "e0"
      },
      {
        "offset": 368,
        "old": "b4fb2b00",
        "new": "fcbf2a00"
      },
      {
        "offset": 444,
        "old": "c8ca000000ba2a007846",
        "new": "d4ca0000000000000000"
      },
      {
        "offset": 792,
        "old": "c8",
        "new": "d4"
      },
      {
        "offset": 1104,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e73747866697800a800000000d033000002000000ba2a"
      },
      {
        "offset": 1140,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 1780379,
        "old": "ff1577fe0200488bd8b901000000ff1551fb0200488bcbff1560fe02004883f80a72e6",
        "new": "e8609b1800909090909090909090909090909090909090909090909090909090909090"
      },
      {
        "offset": 2478793,
        "old": "00000000000000000000",
        "new": "d0330097d03300a0d033"
      },
      {
        "offset": 65223,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fe9c755e4180fe1675584c8b542458488d05ef5cffff4c3bd07418488d05cb5cffff4c3bd0740c488d05a75cffff4c3bd0752ff7442420000200007425440f20c083f801771c48c7442420f0d8ffff4c8d44242033c933d2ff155361eaff85c0742933c9ff15a762eaff4889442420b901000000ff157f5feaff488b4c2420ff158c62eaff4883f80a72e44883c428c3cccccccccccccccccc0105020005320102"
  },
  "Uni181a_STXII": {
    "chip": "85F41043",
    "inf": "a74297c5f535023feaed3307720a911b0c0527e14841ecb0841c8c48fa1b80f4",
    "file": "cmudaxp",
    "version": "10.0.8.1825",
    "service": "cmudaxp",
    "suffix": "Uni181a_STXII-trial03",
    "length": 2818168,
    "base": 2800128,
    "source": "4f6fe36df207268a074cfece9b7e9d480f87175fa439f8c7b769fd9d796455d0",
    "target": "32faee516e241e1ba59b4b13bb9426e231c57cca21561b59916261b454f3cea6",
    "edits": [
      {
        "offset": 286,
        "old": "0e",
        "new": "0f"
      },
      {
        "offset": 309,
        "old": "c8",
        "new": "ca"
      },
      {
        "offset": 361,
        "old": "d0",
        "new": "e0"
      },
      {
        "offset": 368,
        "old": "b4fb2b00",
        "new": "fcbf2a00"
      },
      {
        "offset": 444,
        "old": "c8ca000000ba2a007846",
        "new": "d4ca0000000000000000"
      },
      {
        "offset": 792,
        "old": "c8",
        "new": "d4"
      },
      {
        "offset": 1104,
        "old": "0000000000000000000000000000000000000000000000",
        "new": "2e73747866697800a800000000d033000002000000ba2a"
      },
      {
        "offset": 1140,
        "old": "00000000",
        "new": "20000068"
      },
      {
        "offset": 1780379,
        "old": "ff1577fe0200488bd8b901000000ff1551fb0200488bcbff1560fe02004883f80a72e6",
        "new": "e8609b1800909090909090909090909090909090909090909090909090909090909090"
      },
      {
        "offset": 2478793,
        "old": "00000000000000000000",
        "new": "d0330097d03300a0d033"
      },
      {
        "offset": 65223,
        "old": "c7000000803f",
        "new": "c70000000000"
      }
    ],
    "tail": "9c4883ec204080fe9c755e4180fe1675584c8b542458488d05ef5cffff4c3bd07418488d05cb5cffff4c3bd0740c488d05a75cffff4c3bd0752ff7442420000200007425440f20c083f801771c48c7442420f0d8ffff4c8d44242033c933d2ff155361eaff85c0742933c9ff15a762eaff4889442420b901000000ff157f5feaff488b4c2420ff158c62eaff4883f80a72e44883c428c3cccccccccccccccccc0105020005320102"
  }
}
'@
function Require($condition,$reason){if(!$condition){throw "Refused: $reason"}}
function Digest([byte[]]$data){
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash($data)).Replace('-','')}finally{$sha.Dispose()}
}
function Decode([string]$s){
    [byte[]]$b=New-Object byte[] ($s.Length/2)
    for($i=0;$i -lt $b.Length;$i++){$b[$i]=[Convert]::ToByte($s.Substring(2*$i,2),16)}
    return ,$b
}
function MakeCopy($p,[byte[]]$data){
    Require ($data.Length -eq $p.length -and (Digest $data) -eq $p.source) 'unrecognized driver binary'
    [byte[]]$out=New-Object byte[] ($p.base+512)
    # The signed 1825 image ends in an Authenticode certificate table.
    # Retain only the verified PE prefix for this unsigned output.
    [Array]::Copy($data,0,$out,0,[int]$p.base)
    foreach($edit in $p.edits){
        $old=Decode $edit.old
        $new=Decode $edit.new
        Require ($old.Length -eq $new.Length) 'edit size'
        for($i=0;$i -lt $old.Length;$i++){
            Require ($out[$edit.offset+$i] -eq $old[$i]) "original bytes at $($edit.offset)"
        }
        $new.CopyTo($out,[int]$edit.offset)
    }
    (Decode $p.tail).CopyTo($out,[int]$p.base)
    Require ((Digest $out) -eq $p.target) 'output fingerprint mismatch'
    return ,$out
}
function WriteNew($path,[byte[]]$data){
    $stream=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$stream.Write($data,0,$data.Length)}finally{$stream.Dispose()}
    Require ((Digest ([IO.File]::ReadAllBytes($path))) -eq (Digest $data)) 'write verification failed'
}
function MatchDevice($p,$id,$version,$provider,$infHash){
    $prefix="PCI\VEN_13F6&DEV_8788&SUBSYS_$($p.chip)"
    Require ($id -match ('^'+[regex]::Escape($prefix)+'(?:&REV_[0-9A-F]{2})?\\[^\\]+$')) 'card mismatch'
    Require ($version -eq $p.version -and $provider -eq 'ASUSTeK' -and $infHash -eq $p.inf) 'unknown INF, provider or package version'
}
function VerifyBoard($p,$svc){
    $enum=Get-ItemProperty -LiteralPath "$svc\Enum"
    Require ($enum.Count -eq 1) 'exactly one device must use this service'
    $id=$enum.'0'
    $dev=Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Enum\$id"
    Require ($dev.Service -eq $p.service) 'service binding'
    $meta=Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$($dev.Driver)"
    Require ($meta.InfPath -match '^oem[0-9]+\.inf$') 'unexpected INF name'
    $ih=(Get-FileHash -LiteralPath "$env:SystemRoot\INF\$($meta.InfPath)" -Algorithm SHA256).Hash
    MatchDevice $p $id $meta.DriverVersion $meta.ProviderName $ih
}
function ReadPath($key){return $key.GetValue('ImagePath',$null,'DoNotExpandEnvironmentNames')}
function SwitchPath($key,$from,$to){
    Require ((ReadPath $key) -eq $from) 'service changed or unrecognized'
    Require ($key.GetValueKind('ImagePath') -eq 'ExpandString') 'unexpected service value type'
    $key.SetValue('ImagePath',$to,[Microsoft.Win32.RegistryValueKind]::ExpandString)
    Require ((ReadPath $key) -eq $to) 'service verification failed'
}
function RestoreOriginal($key,$stock,$alt,$source,$p){
    Require ((Digest ([IO.File]::ReadAllBytes($source))) -eq $p.source) 'stock file changed, use original package recovery'
    if((ReadPath $key) -ne $stock){SwitchPath $key $alt $stock}
}
# Verify the embedded signature cryptographically. A local trial signer has no
# public trust chain. Its DER bytes must match the freshly created certificate.
function ReadEmbedded([byte[]]$bytes,[int]$offset){
    Require ($offset -gt 0 -and $offset+8 -le $bytes.Length) 'certificate bounds'
    $size=[BitConverter]::ToUInt32($bytes,$offset)
    Require ($size -eq $bytes.Length-$offset -and [BitConverter]::ToUInt32($bytes,$offset+4) -eq 0x00020200) 'expected one WIN_CERTIFICATE'
    [byte[]]$encoded=New-Object byte[] ($size-8)
    [Array]::Copy($bytes,$offset+8,$encoded,0,$encoded.Length)
    $cms=[Security.Cryptography.Pkcs.SignedCms]::new()
    $cms.Decode($encoded)
    Require ($cms.ContentInfo.ContentType.Value -eq '1.3.6.1.4.1.311.2.1.4' -and $cms.SignerInfos.Count -eq 1) 'expected one Authenticode signer'
    $cms.CheckSignature($true)
    return $cms
}
# Compare absolute instants from the certificate. Do not round-trip through
# local wall time or ambiguous daylight-saving transitions.
function ReadCertificateTime($reader){
    $tag=$reader.PeekTag()
    Require ($tag.TagClass -eq [System.Formats.Asn1.TagClass]::Universal) 'invalid certificate time'
    if($tag.TagValue -eq 23){return $reader.ReadUtcTime(2049).UtcDateTime}
    if($tag.TagValue -eq 24){return $reader.ReadGeneralizedTime().UtcDateTime}
    throw 'Unexpected certificate time encoding'
}
function CertificateWindow($certificate){
    $reader=[System.Formats.Asn1.AsnReader]::new([ReadOnlyMemory[byte]]$certificate.RawData,[System.Formats.Asn1.AsnEncodingRules]::DER)
    $tbs=$reader.ReadSequence().ReadSequence()
    if($tbs.PeekTag().TagClass -eq [System.Formats.Asn1.TagClass]::ContextSpecific){[void]$tbs.ReadEncodedValue()}
    # Serial number, signature algorithm and issuer precede Validity.
    [void]$tbs.ReadIntegerBytes()
    [void]$tbs.ReadSequence()
    [void]$tbs.ReadSequence()
    $valid=$tbs.ReadSequence()
    $from=ReadCertificateTime $valid
    $until=ReadCertificateTime $valid
    $valid.ThrowIfNotEmpty()
    Require ($until -gt $from) 'invalid certificate interval'
    return [pscustomobject]@{From=$from;Until=$until}
}
function AssertCurrentCertificate($certificate){
    $window=CertificateWindow $certificate
    $now=[datetime]::UtcNow
    if($now -lt $window.From -or $now -ge $window.Until){
        $reason=if($now -lt $window.From){'not yet valid'}else{'expired'}
        throw "Signing certificate $reason. UTC now $($now.ToString('u')), valid from $($window.From.ToString('u')) until $($window.Until.ToString('u')). Check Windows date, time, time zone and clock sync."
    }
}
function AssertImage([byte[]]$unsigned,[byte[]]$signed,$certificate){
    AssertImageContent $unsigned $signed $certificate
    AssertCurrentCertificate $certificate
}
function AssertImageContent([byte[]]$unsigned,[byte[]]$signed,$certificate){
    $opt=[BitConverter]::ToInt32($unsigned,60)+24
    Require ([BitConverter]::ToUInt16($unsigned,$opt) -eq 523) 'PE32+ required'
    $ck=$opt+64
    $dir=$opt+144
    $end=$unsigned.Length
    Require ($signed.Length -gt $end+8 -and [BitConverter]::ToUInt32($signed,$dir) -eq $end -and [BitConverter]::ToUInt32($signed,$dir+4) -eq $signed.Length-$end) 'certificate directory'
    $normalized=[byte[]]::new($end)
    [Array]::Copy($signed,$normalized,$end)
    [Array]::Copy($unsigned,$ck,$normalized,$ck,4)
    [Array]::Copy($unsigned,$dir,$normalized,$dir,8)
    Require ((Digest $normalized) -eq (Digest $unsigned)) 'signed image differs from the reference'
    $cms=ReadEmbedded $signed $end
    $signer=$cms.SignerInfos[0]
    Require ($signer.DigestAlgorithm.Value -eq '2.16.840.1.101.3.4.2.1') 'expected SHA256 signature'
    Require ($signer.Certificate -and (Digest $signer.Certificate.RawData) -eq (Digest $certificate.RawData)) 'unexpected signer'
    # The pinned outputs have contiguous raw sections, no overlay, and 8-byte alignment.
    # Hash everything except CheckSum, the security directory entry and its trailing table.
    $hash=[Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
    try{
        $hash.AppendData($signed,0,$ck)
        $hash.AppendData($signed,$ck+4,$dir-$ck-4)
        $hash.AppendData($signed,$dir+8,$end-$dir-8)
        $expected=[BitConverter]::ToString($hash.GetHashAndReset())
    }finally{$hash.Dispose()}
    $reader=[System.Formats.Asn1.AsnReader]::new([ReadOnlyMemory[byte]]$cms.ContentInfo.Content,[System.Formats.Asn1.AsnEncodingRules]::BER)
    $spc=$reader.ReadSequence()
    $subject=$spc.ReadSequence()
    Require ($subject.ReadObjectIdentifier() -eq '1.3.6.1.4.1.311.2.1.15') 'expected PE subject'
    $info=$spc.ReadSequence()
    $algorithm=$info.ReadSequence()
    Require ($algorithm.ReadObjectIdentifier() -eq '2.16.840.1.101.3.4.2.1') 'expected SHA256 image hash'
    if($algorithm.HasData){$algorithm.ReadNull()}
    $algorithm.ThrowIfNotEmpty()
    Require ([BitConverter]::ToString($info.ReadOctetString()) -eq $expected) 'incorrect signed image digest'
    $info.ThrowIfNotEmpty();$spc.ThrowIfNotEmpty();$reader.ThrowIfNotEmpty()
}
# Applies only to newly issued certificates. Existing signatures keep their encoded dates.
function SigningExpiry([datetime]$issuedUtc){
    Require ($issuedUtc.Kind -eq [DateTimeKind]::Utc) 'expected UTC signing time'
    return $issuedUtc.AddYears(10)
}
function VerifySigningExpiry($window,[datetime]$expectedUtc){
    # X.509 encodes time to whole seconds.
    Require ([Math]::Abs(($window.Until-$expectedUtc).TotalSeconds) -lt 1) "unexpected signing certificate expiry. Expected $($expectedUtc.ToString('u')), received $($window.Until.ToString('u'))"
}
function SignLocal($path,[byte[]]$reference,$subject){
    $root=[Environment]::GetFolderPath('ProgramFilesX86')
    $tools=@(Get-ChildItem "$root\Windows Kits\10\bin\*\x64\signtool.exe" -File | Sort-Object FullName)
    Require ($tools.Count -gt 0) 'Microsoft Windows SDK signing tools required'
    $tool=$tools[-1].FullName
    $signature=Get-AuthenticodeSignature -LiteralPath $tool
    Require ($signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match 'O=Microsoft Corporation,') 'unverified SignTool'
    $issued=[datetime]::UtcNow
    $from=$issued.AddMinutes(-10).ToLocalTime()
    $expiryUtc=SigningExpiry $issued
    $until=$expiryUtc.ToLocalTime()
    $cert=New-SelfSignedCertificate -Type CodeSigningCert -Subject $subject -CertStoreLocation Cert:\LocalMachine\My -NotBefore $from -NotAfter $until -KeyExportPolicy NonExportable
    $failure=$null
    try{
        Write-Host ''
        Write-Host '  Driver signature' -ForegroundColor Cyan
        Write-Host '  ----------------'
        Write-Host "  Certificate thumbprint  $($cert.Thumbprint)"
        AssertCurrentCertificate $cert
        $window=CertificateWindow $cert
        VerifySigningExpiry $window $expiryUtc
        Write-Host "  Expiry date      $($window.Until.ToLocalTime().ToString('yyyy-MM-dd HH:mm')) local time."
        WriteNew $path $reference
        & $tool sign /q /fd SHA256 /sm /s My /sha1 $cert.Thumbprint $path | Out-Host
        Require ($LASTEXITCODE -eq 0) 'signing failed'
        $bytes=[IO.File]::ReadAllBytes($path)
        AssertImage $reference $bytes $cert
        $result=@{hash=(Digest $bytes);expires=$window.Until.ToString('o');thumb=$cert.Thumbprint}
    }catch{$failure=$_}
    finally{
        try{Remove-Item -LiteralPath "Cert:\LocalMachine\My\$($cert.Thumbprint)" -DeleteKey}
        catch{Write-Warning "Remove the temporary certificate and key $($cert.Thumbprint) manually. $_";if(!$failure){$failure=$_}}
        # Some Windows builds also cache a public copy in Intermediate CAs.
        foreach($scope in 'LocalMachine','CurrentUser'){
            $copy="Cert:\$scope\CA\$($cert.Thumbprint)"
            try{
                if(Test-Path -LiteralPath $copy){
                    $item=Get-Item -LiteralPath $copy
                    Require (!$item.HasPrivateKey -and (Digest $item.RawData) -eq (Digest $cert.RawData)) 'unexpected CA entry'
                    Remove-Item -LiteralPath $copy -ErrorAction Stop
                }
                Require (!(Test-Path -LiteralPath $copy)) 'CA copy remains'
            }catch{
                Write-Warning "Inspect temporary CA entry $copy manually. $_"
                if(!$failure){$failure=$_}
            }
        }
    }
    if($failure){throw $failure}
    return $result
}

function FileDigest($path){
    if(![IO.File]::Exists($path)){return $null}
    Require (!((Get-Item -Force -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) 'refusing a file link'
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}
function BootUtc {return (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime.ToUniversalTime()}
function TestMode {return ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control').SystemStartOptions -match '\bTESTSIGNING(?:=ON)?(?:\s|$)')}
function TrialRecord($key,$name){
    $raw=$key.GetValue('XonarTrial03')
    if($null -eq $raw){return $null}
    $rec=ConvertFrom-Json -InputObject $raw
    Require ($rec.profile -eq $name) "Different trial recorded. Use $($rec.profile)"
    Require ($rec.hash -match '^[A-Fa-f0-9]{64}$') 'invalid trial record'
    return $rec
}
function SaveRecord($key,$rec){
    $key.SetValue('XonarTrial03',($rec|ConvertTo-Json -Compress),[Microsoft.Win32.RegistryValueKind]::String)
    $key.Flush()
}
function StartPreparation($key,$name,$p,$stock){
    Require ((ReadPath $key) -eq $stock -and $null -eq $key.GetValue('XonarTrial03')) 'service changed'
    $journal=[pscustomobject]@{profile=$name;release=$releaseId;preparing=$true;hash=$p.target;subject="CN=Xonar local trial $([guid]::NewGuid())"}
    SaveRecord $key $journal
    $check=TrialRecord $key $name
    Require ($check.subject -ceq $journal.subject -and $check.preparing -eq $true -and $check.hash -eq $p.target -and $check.release -ceq $releaseId) 'preparation journal failed'
}
function CheckPreparationCertificate($journal){
    Require ($journal.subject -cmatch '\ACN=Xonar local trial [a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}\z') 'invalid preparation subject'
    Write-Host "  Temporary certificate subject   $($journal.subject)"
    $found=$false
    foreach($store in 'Cert:\LocalMachine\My','Cert:\LocalMachine\CA','Cert:\CurrentUser\CA'){
        foreach($item in @(Get-ChildItem -LiteralPath $store -ErrorAction Stop | Where-Object Subject -eq $journal.subject)){
            $found=$true
            Write-Warning "Temporary identity remains in $store   Thumbprint $($item.Thumbprint)"
        }
    }
    Require (!$found) 'Check the temporary certificate and private key using RECOVERY.md, then retry restore.cmd. Journal retained.'
}
function CancelPreparation($key,$name,$p,$stock,$source,$dest,$pending,[bool]$interactive){
    $journal=TrialRecord $key $name
    Require ($journal -and $journal.PSObject.Properties['preparing'] -and $journal.preparing -eq $true -and
        $journal.release -cin @($releaseId,'0.3.0-rc18','0.3.0-rc17','0.3.0-rc16','0.3.0-rc15','0.3.0-rc14','0.3.0-rc13','0.3.0-rc12','0.3.0-rc11','0.3.0-rc10','0.3.0-rc9') -and $journal.hash -eq $p.target) 'no matching preparation journal'
    Require ((ReadPath $key) -eq $stock -and (FileDigest $source) -eq $p.source -and !(Test-Path -LiteralPath $dest)) 'expected original path and no published trial'
    CheckPreparationCertificate $journal
    $actual=FileDigest $pending
    if($actual){
        Write-Warning "Interrupted preparation file $pending SHA256 $actual"
        $file=Get-Item -LiteralPath $pending -Force
        Require (!$file.PSIsContainer -and !($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) 'unexpected pending file'
        if($actual -ne $p.target){
            # Signing can leave a complete signed image or an incomplete write.
            # Never silently delete bytes we cannot verify.
            try{
                $reference=MakeCopy $p ([IO.File]::ReadAllBytes($source))
                $bytes=[IO.File]::ReadAllBytes($pending)
                Require ((Digest $bytes) -eq $actual) 'pending file changed'
                $cms=ReadEmbedded $bytes $reference.Length
                # Deletion only. An expired or future certificate cannot authorize an installation.
                $signer=$cms.SignerInfos[0].Certificate
                Require ($signer.Subject -ceq $journal.subject) 'pending signer differs from preparation journal'
                AssertImageContent $reference $bytes $signer
                $window=CertificateWindow $signer
                Write-Host "  Pending certificate (UTC)  $($window.From.ToString('u')) to $($window.Until.ToString('u'))"
                Write-Host "  Current time (UTC)         $([datetime]::UtcNow.ToString('u'))"
            }catch{
                if(!$interactive){throw 'Unverified pending file preserved. Use restore.cmd.'}
                Write-Warning 'Cannot verify this file. Only remove a known incomplete copy from this attempt.'
                Require ((Read-Host "Type REMOVE $actual to delete this exact file") -ceq "REMOVE $actual") 'cancelled'
            }
        }
        Require ((ReadPath $key) -eq $stock -and (FileDigest $pending) -eq $actual) 'state changed'
        Remove-Item -LiteralPath $pending -ErrorAction Stop
    }
    Require ((ReadPath $key) -eq $stock -and !(Test-Path -LiteralPath $pending) -and !(Test-Path -LiteralPath $dest)) 'unexpected trial files'
    $key.DeleteValue('XonarTrial03',$false)
    $key.Flush()
    Require ($null -eq $key.GetValue('XonarTrial03')) 'preparation record remains'
}
function PublishTrial($key,$rec,$pending,$dest,$stock,$alt){
    $journal=TrialRecord $key $rec.profile
    Require ((ReadPath $key) -eq $stock -and $journal -and $journal.preparing -eq $true -and $journal.release -ceq $releaseId -and $journal.hash -eq $rec.unsignedTarget) 'service or journal changed'
    Require ((FileDigest $pending) -eq $rec.hash) 'pending file changed'
    $stream=[IO.File]::Open($pending,'Open','ReadWrite','None')
    try{$stream.Flush($true)}finally{$stream.Dispose()}
    SaveRecord $key $rec
    [IO.File]::Move($pending,$dest)
    $published=[IO.File]::Open($dest,'Open','ReadWrite','None')
    try{$published.Flush($true)}finally{$published.Dispose()}
    Require ((FileDigest $dest) -eq $rec.hash) 'published file mismatch'
    SwitchPath $key $stock $alt
    $key.Flush()
}
function ReadForRestore($key,$name,$stock,$alt){
    $current=ReadPath $key
    Require ($current -in @($stock,$alt)) 'unrecognized service path'
    try{
        $rec=TrialRecord $key $name
        if($rec -and $rec.PSObject.Properties['preparing']){throw 'Interrupted signing. Use restore.cmd or -Action CancelPreparation.'}
        if($rec){[void]$rec.restoreUtc}
        return $rec
    }catch{
        if($current -ne $alt){throw}
        Write-Warning "Record unreadable. Restoring the confirmed alternate path only. Preserve the record for manual recovery. $_"
        return $null
    }
}
function RestoreTrial($key,$rec,$stock,$alt,$source,$p){
    Require ((FileDigest $source) -eq $p.source) 'unexpected original file'
    $current=ReadPath $key
    Require ($current -in @($stock,$alt)) 'unrecognized service path'
    if($current -eq $alt){
        # Prefer returning to the stock path even if the journal is damaged.
        RestoreOriginal $key $stock $alt $source $p
        $key.Flush()
    }
    if($rec -and ($current -eq $alt -or !$rec.restoreUtc)){
        $rec.restoreUtc=[DateTime]::UtcNow.ToString('o')
        SaveRecord $key $rec
    }
}
# Query live kernel images, never infer a load from the configured service path.
function Initialize-ImageReader {
    if ('XonarImages16' -as [type]) {return}
    Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Security.Principal;
using Microsoft.Win32.SafeHandles;
using System.Runtime.InteropServices;
public static class XonarImages16 {
    [StructLayout(LayoutKind.Sequential)]
    struct Privilege { public uint Count, Low, High, Attributes; }
    [DllImport("advapi32.dll")] static extern bool DuplicateTokenEx(SafeAccessTokenHandle source, uint access, IntPtr attrs, int level, int type, out SafeAccessTokenHandle copy);
    [DllImport("advapi32.dll", CharSet=CharSet.Unicode)] static extern bool LookupPrivilegeValue(string system, string name, out long id);
    [DllImport("advapi32.dll", SetLastError=true)] static extern bool AdjustTokenPrivileges(SafeAccessTokenHandle h, bool all, ref Privilege p, int size, IntPtr old, IntPtr length);
    [DllImport("psapi.dll")] static extern bool EnumDeviceDrivers([Out] IntPtr[] data, int size, out int needed);
    [DllImport("psapi.dll", CharSet=CharSet.Unicode)] static extern int GetDeviceDriverFileName(IntPtr image, StringBuilder name, int capacity);
    public static string[] Read() {
        // Windows 11 24H2 requires SeDebugPrivilege for PSAPI. Scope it to
        // a disposable impersonation token, never the launcher process token.
        using (var user=WindowsIdentity.GetCurrent(TokenAccessLevels.Duplicate)) {
            SafeAccessTokenHandle copy;
            if (!DuplicateTokenEx(user.AccessToken, 0x2E, IntPtr.Zero, 2, 2, out copy)) throw new InvalidOperationException("Cannot copy current token.");
            using (copy) {
                long id;
                if (!LookupPrivilegeValue(null,"SeDebugPrivilege",out id)) throw new InvalidOperationException();
                var p=new Privilege { Count=1, Low=(uint)id, High=(uint)(id>>32), Attributes=2 };
                if (!AdjustTokenPrivileges(copy,false,ref p,0,IntPtr.Zero,IntPtr.Zero) || Marshal.GetLastWin32Error()!=0)
                    throw new InvalidOperationException("Driver inventory unavailable.");
                return WindowsIdentity.RunImpersonated(copy, Snapshot);
            }
        }
    }
    static string[] Snapshot() {
        var data=new IntPtr[4096];
        int bytes=data.Length*IntPtr.Size, needed;
        if (!EnumDeviceDrivers(data,bytes,out needed) || needed<=0 || needed>=bytes || needed%IntPtr.Size!=0)
            throw new InvalidOperationException("Incomplete driver inventory.");
        var paths=new string[needed/IntPtr.Size];
        var name=new StringBuilder(32768);
        for(int i=0;i<paths.Length;i++) {
            name.Clear();
            int n=data[i]==IntPtr.Zero ? 0 : GetDeviceDriverFileName(data[i],name,name.Capacity);
            if(n<=0 || n>=name.Capacity-1) throw new InvalidOperationException("Unreadable driver path.");
            paths[i]=name.ToString();
        }
        return paths;
    }
}
'@
}
function Read-DriverImages {
    Initialize-ImageReader
    [XonarImages16]::Read()
}
function Test-LoadedImage($expected,$other) {
    $names=@([IO.Path]::GetFileName($expected),[IO.Path]::GetFileName($other))
    $absolute=Join-Path ([Environment]::SystemDirectory) "drivers\$($names[0])"
    $found=@(foreach($path in (Read-DriverImages)){
        if([IO.Path]::GetFileName($path) -in $names){$path}
    })
    return ($found.Count -eq 1 -and $found[0] -in @($expected,$absolute,"\??\$absolute"))
}
function Get-ImageState($expected,$other) {
    try {
        if(Test-LoadedImage $expected $other){return 'Verified'}
        return 'Mismatch'
    }catch{return 'Unavailable'}
}
function Get-BoardInstance($p,$svc){
    VerifyBoard $p $svc
    $id=(Get-ItemProperty -LiteralPath "$svc\Enum").'0'
    $devices=@(Get-CimInstance Win32_PnPEntity -Filter "Service='$($p.service)'" -ErrorAction Stop)
    Require ($devices.Count -eq 1 -and $devices[0].DeviceID -eq $id -and $id -match '^PCI\\[A-Z0-9_&]+\\[A-Z0-9_&]+$' -and
        $devices[0].ConfigManagerErrorCode -eq 0 -and $devices[0].Status -eq 'OK') 'The sound card changed or is not available.'
    return $id
}
function Wait-BoardRestart($proc){
    for($n=1;$n -le 3;$n++){
        if($proc.WaitForExit(30000)){return}
        if($n -lt 3){Write-Host '  Windows is still restarting the sound card. Please wait.'}
    }
    throw [TimeoutException]::new('The sound card did not restart within 90 seconds.')
}
function Restart-Board($id){
    $info=[Diagnostics.ProcessStartInfo]::new((Join-Path ([Environment]::SystemDirectory) 'pnputil.exe'))
    $info.UseShellExecute=$false
    $info.RedirectStandardOutput=$info.RedirectStandardError=$true
    $info.ArgumentList.Add('/restart-device')
    $info.ArgumentList.Add($id)
    $proc=[Diagnostics.Process]::Start($info)
    try {
        # Drain both streams asynchronously. Never kill a pending PnP operation.
        $stdout=$proc.StandardOutput.ReadToEndAsync()
        $stderr=$proc.StandardError.ReadToEndAsync()
        Wait-BoardRestart $proc
        if($proc.ExitCode -ne 0){
            Write-Host '  Windows diagnostic information'
            foreach($stream in $stdout,$stderr){
                if($stream.IsCompletedSuccessfully){Write-Host $stream.Result.Trim()}
            }
        }
        Require ($proc.ExitCode -eq 0) "Windows returned code $($proc.ExitCode) for the sound card restart."
    } finally {$proc.Dispose()}
}
function Require-Inventory($stock,$alt){
    $result=Get-ImageState $stock $alt
    Require ($result -ne 'Unavailable') 'Windows cannot list the drivers in use. Run as administrator. If this fails again, stop.'
    Require ($result -eq 'Verified') 'Windows cannot confirm the original driver in memory. Stop setup.'
}
function Require-RestartComplete($rec){
    if($rec -and $rec.PSObject.Properties['restartTimeoutUtc']){
        Require ((BootUtc) -gt ([datetime]$rec.restartTimeoutUtc).ToUniversalTime()) 'Restart Windows before you continue recovery.'
    }
}
function Invoke-BoardReload($install,$key,$rec,$p,$name,$svc,$stock,$alt,$source,$dest,$pending){
    Require-RestartComplete $rec
    $expected,$old=if($install){$alt,$stock}else{$stock,$alt}
    $before=ReportStatus $key $rec $p $name $svc $stock $alt $source $dest $pending
    Require ($before.Configured -eq $expected -and $before.TrialIdentityOK -and $before.StockHashOK -and
        $before.TrialHashOK -and $before.CandidateOK -and !$before.PendingHash -and
        $before.DeviceAndBindingOK -and $before.ServiceState -eq 'Running') 'The files or the sound card did not pass the checks.'
    if($install){
        Require ($before.Result -eq 'STAGED - RESTART REQUIRED' -and $before.TestMode -and $before.ExpiryUtc -gt [datetime]::UtcNow) 'The patched driver is not ready.'
    }else{
        Require ($before.RestoreUtc -and $before.LastBootUtc -le $before.RestoreUtc) 'The original driver is not ready.'
    }
    $id=Get-BoardInstance $p $svc
    # A cancelled installation can leave the original running.
    if($install -or !(Test-LoadedImage $stock $alt)){
        Require (Test-LoadedImage $old $expected) 'Setup could not identify the driver in use.'
        Require ((ReadPath $key) -eq $expected) 'service changed'
        try { Restart-Board $id }
        catch [TimeoutException] {
            # Do not query the device here. Its PnP request can still be pending.
            try {
                $rec | Add-Member -NotePropertyName restartTimeoutUtc -NotePropertyValue ([datetime]::UtcNow.ToString('o')) -Force
                try {SaveRecord $key $rec} catch {Write-Warning 'Cannot save the restart marker. Use manual recovery.'}
                RestoreTrial $key $rec $stock $alt $source $p
                Require ((ReadPath $key) -eq $stock -and (FileDigest $source) -eq $p.source) 'original not verified'
                SaveRecord $key $rec
            } catch {
                throw [TimeoutException]::new('Recovery failed. Do not restart Windows. Read patcher\RECOVERY.md.')
            }
            throw [TimeoutException]::new('Sound card restart timed out after 90 seconds. Setup verified the original driver path. Keep the patch files. Restart Windows. Open restore.cmd.')
        }
        for($attempt=0;$attempt -lt 10;$attempt++){
            Start-Sleep -Milliseconds 500
            try{
                if((Get-BoardInstance $p $svc) -ne $id){throw 'device changed'}
                if(Test-LoadedImage $expected $old){break}
            }catch{continue}
        }
        Require ($attempt -lt 10) 'Windows did not confirm the new driver.'
    }
    $rec | Add-Member -NotePropertyName liveImage -NotePropertyValue $expected -Force
    $after=ReportStatus $key $rec $p $name $svc $stock $alt $source $dest $pending
    Require ($after.LiveVerified -and $after.Configured -eq $expected -and $after.TrialHashOK -and
        $after.CandidateOK -and !$after.PendingHash -and (Get-BoardInstance $p $svc) -eq $id) 'The driver did not pass the checks.'
    SaveRecord $key $rec
}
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
function Get-RepairRecord($key,$name){
    $raw=$key.GetValue('XonarTrial03')
    Require ($raw -is [string] -and $key.GetValueKind('XonarTrial03') -eq 'String') 'expected a text record'
    $parsed=$null
    try {$parsed=ConvertFrom-Json -InputObject $raw -ErrorAction Stop}catch{}
    if($parsed -is [pscustomobject]){
        Require (!$parsed.PSObject.Properties['preparing']) 'use interrupted signing recovery first'
        if($parsed.PSObject.Properties['profile'] -and $parsed.profile){
            Require ($parsed.profile -eq $name) 'profile mismatch'
            Require (!(Test-RecordShape $parsed)) 'record is not damaged'
        }
        Require-RestartComplete $parsed
    }
    return $raw
}
function Get-RepairEvidence($key,$name,$p,$svc,$stock,$alt,$source,$pending,$dest){
    Require ($key.GetValueKind('ImagePath') -eq 'ExpandString' -and (ReadPath $key) -eq $stock) 'restore the original path first'
    Require ($null -eq $key.GetValue('STX1msTrialSHA256')) 'older installation detected'
    Require (!(Test-Path -LiteralPath $pending -ErrorAction Stop)) 'pending file found. Keep the files. See RECOVERY.md.'
    $state=ReportStatus $key $null $p $name $svc $stock $alt $source $dest $pending
    Require ($state.Result -in 'STOCK CONFIGURED','STOCK CONFIGURED / TRIAL LEFTOVERS PRESENT') 'expected a healthy original driver'
    foreach($entry in $profiles.PSObject.Properties.Value){
        if($entry.service -ne $p.service){continue}
        $path=Join-Path ([IO.Path]::GetDirectoryName($dest)) "$($entry.file)-$($entry.suffix).sys"
        if($path -ne $dest){
            Require (!(Test-Path -LiteralPath $path) -and !(Test-Path -LiteralPath "$path.pending.sys")) 'other patch files detected'
        }
    }
    Require ((Get-ImageState $stock $alt) -eq 'Verified') 'cannot verify the original driver in memory'
    if(!$state.SignedHash){
        Require (!(Test-Path -LiteralPath $dest)) 'unexpected file at patch path'
        return $null
    }
    $unsigned=MakeCopy $p ([IO.File]::ReadAllBytes($source))
    $signed=[IO.File]::ReadAllBytes($dest)
    Require ((Digest $signed) -eq $state.SignedHash) 'patch file changed'
    $cms=ReadEmbedded $signed $unsigned.Length
    AssertImageContent $unsigned $signed $cms.SignerInfos[0].Certificate
    return $state.SignedHash
}
function RepairRecord($key,$name,$p,$svc,$stock,$alt,$source,$pending,$dest){
    $raw=Get-RepairRecord $key $name
    $hash=Get-RepairEvidence $key $name $p $svc $stock $alt $source $pending $dest
    Write-Host '  Original driver SHA-256'
    Write-Host "  $($p.source)"
    Write-Host '  Setup will save a copy of the damaged record in the service key.'
    if($hash){
        Write-Host "  Patch file   $dest"
        Write-Host '  Patch SHA-256'
        Write-Host "  $hash"
        Write-Host '  Setup will then delete this patch file and the damaged record.'
    }else{
        Write-Host '  No patch files remain. Setup will remove only the damaged record.'
    }
    Write-Host '  Press Enter to cancel.'
    Require ((Read-Host '  Type REPAIR to continue') -ceq 'REPAIR') 'cancelled'
    Require ((Get-RepairRecord $key $name) -ceq $raw) 'record changed'
    Require ((Get-RepairEvidence $key $name $p $svc $stock $alt $source $pending $dest) -eq $hash) 'driver changed'
    $archive='XonarTrial03Backup_'+[guid]::NewGuid().ToString('N')
    Require ($null -eq $key.GetValue($archive)) 'archive already exists'
    $key.SetValue($archive,$raw,[Microsoft.Win32.RegistryValueKind]::String)
    $key.Flush()
    Require ($key.GetValue($archive) -ceq $raw) 'cannot verify backup'
    Write-Host "  Backup in $svc"
    Write-Host "  Value name    $archive"
    Require ((Get-RepairRecord $key $name) -ceq $raw -and (ReadPath $key) -eq $stock -and
        (FileDigest $dest) -eq $hash -and (Get-ImageState $stock $alt) -eq 'Verified') 'state changed'
    if($hash){Remove-Item -LiteralPath $dest -ErrorAction Stop}
    Require (!(Test-Path -LiteralPath $dest) -and (Get-RepairRecord $key $name) -ceq $raw) 'check recovery files'
    $key.DeleteValue('XonarTrial03',$true)
    $key.Flush()
}
function CleanTrial($key,$rec,$stock,$source,$p,$pending,$dest,$boot,$alt,$svc,$profileName){
    Require-RestartComplete $rec
    Require ((ReadPath $key) -eq $stock -and (FileDigest $source) -eq $p.source) 'restore the original first'
    if($rec){
        Require ([bool]$rec.restoreUtc) 'run Restore to record recovery, then restart before Clean'
        if($boot -le ([datetime]$rec.restoreUtc).ToUniversalTime()){
            Require ($rec.PSObject.Properties['liveImage'] -and $rec.liveImage -ceq $stock) 'restart after Restore first'
        }
    }
    # Never rely on wall-clock order or a saved marker alone.
    $verified=ReportStatus $key $rec $p $profileName $svc $stock $alt $source $dest $pending
    Require ($verified.Configured -eq $stock -and $verified.DeviceAndBindingOK -and
        $verified.ServiceState -eq 'Running' -and $verified.ServicePath -in @($source,$stock)) 'Check the original driver before cleanup.'
    Require ((Get-ImageState $stock $alt) -eq 'Verified') 'Cannot verify the original driver in memory. Keep the patch files.'
    foreach($path in @($pending,$dest)){
        $actual=FileDigest $path
        if(!$actual){continue}
        if($rec){
            Require ($actual -eq $rec.hash) "unexpected trial hash, preserving $path"
        }else{
            Write-Warning "Unrecorded trial file $path SHA256 $actual. Only remove a known leftover after a stock restart."
            Require ((Read-Host "Type REMOVE $actual to delete this exact file") -ceq "REMOVE $actual") 'cancelled'
        }
        Require ((ReadPath $key) -eq $stock -and (FileDigest $path) -eq $actual) 'state changed'
        Require ((Get-ImageState $stock $alt) -eq 'Verified') 'The loaded driver changed. Keep the patch files.'
        Remove-Item -LiteralPath $path -ErrorAction Stop
    }
    $key.DeleteValue('XonarTrial03',$false)
    $key.Flush()
}
function ReportStatus($key,$rec,$p,$name,$svc,$stock,$alt,$source,$dest,$pending){
    $configured=ReadPath $key
    $boot=BootUtc
    $mode=TestMode
    $state=Get-CimInstance Win32_SystemDriver -Filter "Name='$($p.service)'" -ErrorAction Stop
    $devices=@(Get-CimInstance Win32_PnPEntity -Filter "Service='$($p.service)'" -ErrorAction Stop)
    $binding=$true
    try{VerifyBoard $p $svc}catch{$binding=$false;Write-Warning "$_"}
    $good=$binding -and $devices.Count -eq 1 -and $devices[0].ConfigManagerErrorCode -eq 0 -and $devices[0].Status -eq 'OK'
    $orig=(FileDigest $source) -eq $p.source
    $actual=FileDigest $dest
    $pub=$null;$stage=$null;$expiry=$null;$restore=$null
    if($rec){$pub=$rec.hash;$stage=([datetime]$rec.stageUtc).ToUniversalTime();$expiry=([datetime]$rec.expires).ToUniversalTime();if($rec.restoreUtc){$restore=([datetime]$rec.restoreUtc).ToUniversalTime()}}
    $recordRelease=$null
    $recordTarget=$null
    if($rec){
        if($rec.PSObject.Properties['release']){$recordRelease=$rec.release}
        if($rec.PSObject.Properties['unsignedTarget']){$recordTarget=$rec.unsignedTarget}
    }
    $identityOK=$recordRelease -is [string] -and $recordRelease -cin @($releaseId,'0.3.0-rc18','0.3.0-rc17','0.3.0-rc16','0.3.0-rc15','0.3.0-rc14','0.3.0-rc13','0.3.0-rc12','0.3.0-rc11','0.3.0-rc10','0.3.0-rc9','0.3.0-rc8') -and
        $recordTarget -is [string] -and $recordTarget -eq $p.target
    $match=$null -ne $pub -and $actual -eq $pub
    $candidateOK=$false
    if($match -and $orig -and $identityOK){
        try{
            $unsigned=MakeCopy $p ([IO.File]::ReadAllBytes($source))
            $signed=[IO.File]::ReadAllBytes($dest)
            Require ((Digest $signed) -eq $pub) 'trial changed during inspection'
            $embedded=ReadEmbedded $signed $unsigned.Length
            $signer=$embedded.SignerInfos[0].Certificate
            Require ($signer.Thumbprint -eq $rec.thumb) 'trial signer mismatch'
            AssertImage $unsigned $signed $signer
            $candidateOK=$true
        }catch{Write-Warning "Cannot confirm the signed trial matches this candidate. $_"}
    }
    $live=$false
    $inventory='NotChecked'
    $savedImage=if($rec -and $rec.PSObject.Properties['liveImage']){$rec.liveImage}else{$null}
    $result='INCOMPLETE OR INCONSISTENT - DO NOT USE'
    if($state -and $state.State -eq 'Running' -and $good -and $orig){
        if($configured -eq $stock -and $state.PathName -in @($source,$stock)){
            $result='STOCK CONFIGURED'
            if($restore -and $identityOK -and ($boot -gt $restore -or $savedImage -ceq $stock)){
                $inventory=Get-ImageState $stock $alt
                $live=$inventory -eq 'Verified' -and $savedImage -ceq $stock
            }
            if($rec -and !$live -and (!$restore -or $boot -le $restore)){$result='STOCK CONFIGURED - VERIFY RESTART BEFORE CLEANUP'}
        }elseif($configured -eq $alt -and $match -and $candidateOK -and !$restore){
            if(($boot -gt $stage -or $savedImage -ceq $alt) -and $state.PathName -in @($dest,$alt) -and $mode -and $expiry -gt [DateTime]::UtcNow){
                $inventory=Get-ImageState $alt $stock
                $live=$inventory -eq 'Verified' -and $savedImage -ceq $alt
            }
            if($live){$result='TRIAL VERIFIED AFTER DEVICE RELOAD'}
            elseif($boot -le $stage){$result='STAGED - RESTART REQUIRED'}
            elseif($state.PathName -in @($dest,$alt) -and $mode -and $expiry -gt [DateTime]::UtcNow){$result='TRIAL CONSISTENT AFTER RESTART'}
        }
    }
    if($inventory -eq 'Unavailable'){$result='DRIVER INVENTORY UNAVAILABLE'}
    if($inventory -eq 'Mismatch'){$result='LOADED DRIVER MISMATCH'}
    $pendingHash=FileDigest $pending
    if($configured -eq $alt -and !$identityOK){$result='UNKNOWN OR DIFFERENT TRIAL BUILD - DO NOT USE'}
    if($configured -eq $alt -and $expiry -and $expiry -le [DateTime]::UtcNow){$result='CERTIFICATE EXPIRED - RESTORE BEFORE USE'}
    if($configured -eq $stock -and ($actual -or $pendingHash)){$result+=" / TRIAL LEFTOVERS PRESENT"}
    if($configured -eq $alt -and $pendingHash){$result='UNEXPECTED PENDING FILE - DO NOT USE'}
    [pscustomobject]@{Result=$result;Profile=$name;Configured=$configured;ServicePath=${state}?.PathName;ServiceState=${state}?.State
        DeviceProblemCodes=(($devices | ForEach-Object ConfigManagerErrorCode) -join ',');DeviceAndBindingOK=$good;TestMode=$mode;StockHashOK=$orig
        Release=$releaseId;UnsignedTarget=$p.target;RecordedRelease=$recordRelease
        RecordedUnsignedTarget=$recordTarget;TrialIdentityOK=$identityOK
        SignedHash=$actual;RecordedHash=$pub;TrialHashOK=$match;CandidateOK=$candidateOK;PendingHash=$pendingHash
        ImageState=$inventory;BindingOK=$binding;LiveVerified=$live;LastBootUtc=$boot;StageUtc=$stage;RestoreUtc=$restore;ExpiryUtc=$expiry}
}

function ConfirmStage($profileName){
    Write-Host ''
    Write-Host "  Selected driver   $profileName" -ForegroundColor Cyan
    Write-Host '  Setup will sign a copy of this driver.'
    Write-Host '  Press Enter to cancel.'
    Write-Host ''
    $answer=Read-Host '  Type "install" to proceed'
    Require ([string]::Equals(([string]$answer).Trim(),'install',[StringComparison]::OrdinalIgnoreCase)) 'cancelled'
}

# Main
Require ([Environment]::Is64BitProcess -and $env:PROCESSOR_ARCHITECTURE -eq 'AMD64' -and [Environment]::OSVersion.Version.Build -ge 22000) 'Windows 11 x64 required'
$profileName=$Package+'_'+$Card
$p=$profiles.$profileName
$outputFile=Join-Path $PSScriptRoot "$profileName-unsigned.sys"
if($PSBoundParameters.ContainsKey('DriverFile') -or $PSBoundParameters.ContainsKey('InfFile')){
    Require ($Action -in 'Check','Build') 'file inputs are offline only'
    Require ($DriverFile -and $InfFile) 'both DriverFile and InfFile are required'
    $srcFile=Get-Item -LiteralPath $DriverFile
    $infSource=Get-Item -LiteralPath $InfFile
    Require ($srcFile -is [IO.FileInfo] -and $infSource -is [IO.FileInfo]) 'expected regular files'
    Require ($srcFile.Length -eq $p.length) 'unrecognized driver size'
    Require ((Get-FileHash -LiteralPath $infSource.FullName -Algorithm SHA256).Hash -eq $p.inf) 'INF does not match the card and package'
    $data=MakeCopy $p ([IO.File]::ReadAllBytes($srcFile.FullName))
    if($Action -eq 'Build'){WriteNew $outputFile $data}
    Write-Host "$profileName offline $Action passed. File check only. Unsigned SHA256 $($p.target)"
    return
}
$sub="SYSTEM\CurrentControlSet\Services\$($p.service)"
$svc="HKLM:\$sub"
$drivers=[Environment]::SystemDirectory+'\drivers'
$source="$drivers\$($p.file).sys"
$dest="$drivers\$($p.file)-$($p.suffix).sys"
$stock="\SystemRoot\system32\drivers\$($p.file).sys"
$alt="\SystemRoot\system32\drivers\$($p.file)-$($p.suffix).sys"
$write=$Action -in 'Stage','Restore','Clean','CancelPreparation','ReloadTrial','ReloadStock','RepairRecord'
if($write){
    Require (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) 'administrator required'
}
$mutex=$null
$locked=$false
$handle=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($sub,$write)
Require ($null -ne $handle) 'expected audio service missing'
$pending="$dest.pending.sys"
try{
    if($write){
        $mutex=[Threading.Mutex]::new($false,'Global\XonarTrial03-Change')
        try{$locked=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$locked=$true}
        Require $locked 'another change in progress'
    }
    if($Action -eq 'RepairRecord'){
        RepairRecord $handle $profileName $p $svc $stock $alt $source $pending $dest
        return
    }
    if($Action -eq 'CancelPreparation'){
        CancelPreparation $handle $profileName $p $stock $source $dest $pending $true
        return
    }
    $rec=if($Action -eq 'Restore'){ReadForRestore $handle $profileName $stock $alt}else{TrialRecord $handle $profileName}
    if($rec -and $rec.PSObject.Properties['preparing']){throw 'Interrupted signing. Use restore.cmd to cancel preparation.'}
    if($Action -in 'ReloadTrial','ReloadStock'){
        Invoke-BoardReload ($Action -eq 'ReloadTrial') $handle $rec $p $profileName $svc $stock $alt $source $dest $pending
        return
    }
    if($Action -eq 'Status'){
        $report=ReportStatus $handle $rec $p $profileName $svc $stock $alt $source $dest $pending
        if($report.ImageState -eq 'Unavailable'){
            Write-Warning 'Windows cannot list the drivers in use. Open PowerShell as administrator. Run Status again. Keep the patch files.'
        }
        $report
        return
    }
    if($Action -eq 'Restore'){
        RestoreTrial $handle $rec $stock $alt $source $p
        Write-Host 'Setup selected the original driver.'
        Write-Host 'Check the previous Test Mode setting.'
        Write-Host 'Restart Windows before you run Clean.'
        return
    }
    Require ((ReadPath $handle) -eq $stock) 'expected original path. Use Status or Restore'
    if($Action -eq 'Clean'){
        CleanTrial $handle $rec $stock $source $p $pending $dest (BootUtc) $alt $svc $profileName
        Write-Host 'Cleanup complete. Check your Test Mode setting.'
        return
    }
    Require ($handle.GetValueKind('ImagePath') -eq 'ExpandString') 'unexpected service value type'
    VerifyBoard $p $svc
    $data=MakeCopy $p ([IO.File]::ReadAllBytes($source))
    if($Action -ne 'Stage'){Write-Host "$profileName checked. Unsigned candidate SHA256 $($p.target)"}
    if($Action -eq 'Check'){return}
    if($Action -eq 'Build'){WriteNew $outputFile $data;return}
    Require ($Action -eq 'Stage') 'unknown action'
    Require (!$rec -and $null -eq $handle.GetValue('STX1msTrialSHA256') -and !(Test-Path -LiteralPath $dest) -and !(Test-Path -LiteralPath $pending)) 'previous trial or leftover present'
    try {$flag=(Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop).UEFISecureBootEnabled}
    catch {throw 'Setup cannot check Secure Boot. Stop setup. Check Secure Boot State in System Information.'}
    Require ($flag -is [int] -and $flag -eq 0) 'Secure Boot must be off. Check System Information.'
    Require (TestMode) 'active Test Mode required, see GUIDE.md'
    $before=ReportStatus $handle $rec $p $profileName $svc $stock $alt $source $dest $pending
    Require ($before.Result -eq 'STOCK CONFIGURED') 'healthy stock device and running service required'
    Write-Host ''
    Write-Host '  Final approval' -ForegroundColor Cyan
    Write-Host '  --------------'
    Write-Host '  The patch can cause loud noise or prevent Windows from starting.' -ForegroundColor Yellow
    Require-Inventory $stock $alt
    ConfirmStage $profileName
    Require-Inventory $stock $alt
    try{
        # Fixed pending filename under the protected drivers directory on the same volume.
        StartPreparation $handle $profileName $p $stock
        $preparing=TrialRecord $handle $profileName
        $signed=SignLocal $pending $data $preparing.subject
        VerifyBoard $p $svc
        Require ((FileDigest $source) -eq $p.source) 'source changed'
        $rec=[pscustomobject]@{profile=$profileName;release=$releaseId;unsignedTarget=$p.target;hash=$signed.hash;expires=$signed.expires;thumb=$signed.thumb
            stageUtc=[datetime]::UtcNow.ToString('o');restoreUtc=$null}
        PublishTrial $handle $rec $pending $dest $stock $alt
    }catch{
        $originalFailure=$_
        try{
            $journal=TrialRecord $handle $profileName
            if($journal -and $journal.PSObject.Properties['preparing']){
                CancelPreparation $handle $profileName $p $stock $source $dest $pending $false
            }
        }catch{Write-Warning "Preparation cleanup incomplete. Use restore.cmd. $_"}
        Write-Warning 'Setup could not prepare the patch.'
        Write-Host '  Read patcher\RECOVERY.md before you restart Windows.'
        throw $originalFailure
    }
    Write-Host '  Setup prepared the signed copy.'
}finally{
    if($locked){$mutex.ReleaseMutex()}
    if($mutex){$mutex.Dispose()}
    $handle.Dispose()
}
