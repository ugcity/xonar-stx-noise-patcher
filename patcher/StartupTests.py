"""Windows RemoteSigned smoke tests for run-patch.cmd using harmless local script doubles.

Run with Python (without -O) and pass the full path to the installed x64 pwsh.exe.
Only test files in the generated temporary directory get an Internet zone mark.
"""
import os, sys, subprocess, hashlib, tempfile
from pathlib import Path

def test_launcher(pwsh, d):
    repo = Path(__file__).resolve().parent.parent
    scripts=d/'patcher'
    scripts.mkdir()
    (d/'restore.cmd').write_bytes((repo/'restore.cmd').read_bytes())
    launcher=d/'run-patch.cmd'
    engine=scripts/'Xonar.ps1'
    guide=scripts/'Start.ps1'
    other=scripts/'Other.ps1'
    cmd=Path(os.environ['SystemRoot'])/'System32'/'cmd.exe'
    ps5=cmd.parent/'WindowsPowerShell'/'v1.0'/'powershell.exe'
    ps7=Path(pwsh).resolve()
    assert ps7.is_file() and ps5.is_file() and cmd.is_file()
    policy = subprocess.check_output([str(ps7), '-NoProfile', '-Command', 'Get-ExecutionPolicy; Get-ExecutionPolicy -Scope MachinePolicy; Get-ExecutionPolicy -Scope UserPolicy'], text=True)
    if policy.split() != ['RemoteSigned', 'Undefined', 'Undefined']:
        raise SystemExit('Use a Windows test host already running unmanaged RemoteSigned. Leave policy unchanged.')
    env=dict(os.environ,ProgramFiles=str(d/'missing'),LOCALAPPDATA=str(d/'missing'))
    raw=(repo/'run-patch.cmd').read_bytes()
    assert b'--installer-type wix' in raw
    assert b' -ExecutionPolicy' not in raw
    assert b'Set-ExecutionPolicy' not in raw
    def run(name,code,msg,answer=b'\r\n',entry='run-patch.cmd'):
        r=subprocess.run([str(cmd),'/d','/c',entry],input=answer,capture_output=True,cwd=d,timeout=30,env=env)
        output=(r.stdout+r.stderr).decode('utf-8',errors='replace')
        assert r.returncode==code and msg in output,(name,r.returncode,output)
        print('PASS',name,flush=True)
        return output
    def mark(p):
        return Path(str(p)+':Zone.Identifier')
    def zone(p,zone=3):
        mark(p).write_bytes(f'[ZoneTransfer]\r\nZoneId={zone}\r\n'.encode())
    def h(b):return hashlib.sha256(b).hexdigest().upper().encode('ascii')
    launcher.write_bytes(raw)
    run('Incomplete package',1,'whole ZIP')
    guide.write_bytes(b"param([switch]$RestoreOnly,[string]$StartPin)\r\nif ($RestoreOnly) {Write-Host 'RESTORE-ONLY'}; Write-Host 'GUIDE-STARTED'; & (Join-Path $PSScriptRoot 'Xonar.ps1')\r\n")
    engine.write_bytes(b"Write-Host 'ENGINE-STARTED'\r\n")
    other.write_bytes(b"throw 'unrelated'\r\n")
    zone(other)
    run('Missing WinGet and PowerShell',1,'Install Microsoft PowerShell')
    host=raw.replace(rb'%ProgramFiles%\PowerShell\7\pwsh.exe',str(ps5).encode('ascii')).replace(rb'%LocalAppData%\Microsoft\WindowsApps\pwsh.exe',str(ps7).encode('ascii'))
    assert b'%LocalAppData%\\Microsoft\\WindowsApps\\pwsh.exe' not in host
    # Use a harmless pair of scripts in place of the launcher and engine.
    for file in (guide,engine):
        pin=h((repo/'patcher'/file.name).read_bytes())
        assert host.count(pin)==(2 if file==guide else 1), file
        host=host.replace(pin,h(file.read_bytes()))
    launcher.write_bytes(host)
    assert 'RESTORE-ONLY' not in run('Existing unmarked scripts',0,'ENGINE-STARTED')
    run('Restore dispatch',0,'RESTORE-ONLY',entry='restore.cmd')
    zone(guide)
    zone(engine)
    # The normal -File path must actually be blocked on this test host.
    orig=subprocess.run([str(ps7),'-NoProfile','-File',str(guide)],capture_output=True,timeout=20,env=env)
    assert orig.returncode!=0 and b'GUIDE-STARTED' not in orig.stdout and orig.stderr,orig
    print('PASS Real RemoteSigned rejection before approval',flush=True)
    output=run('Default decline',20,'No scripts unblocked.',b'\r\n\r\n')
    assert 'GUIDE-STARTED' not in output and mark(guide).exists() and mark(engine).exists()
    for file in (guide,engine):
        saved=file.read_bytes()
        file.write_bytes(saved+b' ')
        zone(file)
        output=run('Changed '+file.name,21,'Unexpected '+file.name,b'y\r\n\r\n')
        assert 'GUIDE-STARTED' not in output and mark(guide).exists() and mark(engine).exists()
        file.write_bytes(saved)
        zone(file)
    zone(engine,4)
    run('Restricted zone',21,'Cannot approve the download zone',b'y\r\n\r\n')
    assert mark(guide).exists() and mark(engine).exists()
    zone(engine)
    for stricter in ('AllSigned','Restricted'):
        launcher.write_bytes(host.replace(b'$policy=Get-ExecutionPolicy;',f"$policy='{stricter}';".encode()))
        run('Simulated policy '+stricter,21,'This unsigned package cannot run',b'y\r\n\r\n')
        assert mark(guide).exists() and mark(engine).exists()
    launcher.write_bytes(host.replace(b'(Get-ExecutionPolicy -Scope MachinePolicy)',b"'RemoteSigned'"))
    run('Simulated managed machine',21,'organization manages script policy',b'y\r\n\r\n')
    assert mark(guide).exists() and mark(engine).exists()
    launcher.write_bytes(host)
    output=run('Explicit approval for both files',0,'ENGINE-STARTED',b'y\r\n\r\n')
    assert 'GUIDE-STARTED' in output and 'Start.ps1, Xonar.ps1' in output
    assert not mark(guide).exists() and not mark(engine).exists() and mark(other).exists()
    output=run('Second launch',0,'ENGINE-STARTED')
    assert 'Unblock the listed scripts' not in output
    zone(engine)
    output=run('Only engine marked',0,'ENGINE-STARTED',b'y\r\n\r\n')
    assert 'Start.ps1, Xonar.ps1' not in output and 'Xonar.ps1' in output and mark(other).exists()
    assert not mark(guide).exists() and not mark(engine).exists()
    # Simulate the successful handoff with a harmless stub. The launching
    # batch must exit without waiting, drawing a second banner or pausing.
    previous=h(guide.read_bytes())
    guide.write_bytes(guide.read_bytes()+b"exit 30\r\n")
    launcher.write_bytes(host.replace(previous,h(guide.read_bytes())))
    for entry in ('run-patch.cmd','restore.cmd'):
        output=run('Single-window handoff '+entry,0,'GUIDE-STARTED',entry=entry)
        assert output.count('GUIDE-STARTED')==1 and 'Press any key' not in output and 'Setup stopped' not in output
        assert ('RESTORE-ONLY' in output)==(entry=='restore.cmd')
    print('No live driver, elevation, reboot or policy changes.',flush=True)

if __name__ == '__main__':
    if os.name != 'nt' or len(sys.argv) != 2 or not __debug__:
        raise SystemExit('Run on Windows without -O and supply the full path to PowerShell 7 x64.')
    temp_root = Path(tempfile.gettempdir()).resolve()
    with tempfile.TemporaryDirectory(prefix='Run check ! & [demo] ', dir=temp_root) as work:
        test_dir = Path(work).resolve()
        if test_dir.parent != temp_root:
            raise RuntimeError('Unexpected temporary folder')
        test_launcher(sys.argv[1], test_dir)
