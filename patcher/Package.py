"""Build or verify the exact allowlisted guided ZIP. Run from a clean source tree."""
import hashlib
import io
from pathlib import Path
import subprocess
import sys
import zipfile

root = Path(__file__).resolve().parent.parent
version = '1.0.0'
tag = 'v' + version
name = f'xonar-stx-noise-patcher-{version}.zip'
sources = ['restore.cmd', 'run-patch.cmd'] + ['patcher/' + item for item in """
GUIDE.md GainReplay.py LICENSE.txt Launcher.Tests.ps1 Lifecycle.ps1 Package.py Pairs.ps1
RECOVERY.md RELEASE.md Start.ps1 StartupTests.py Timing.asm Timing1825.asm
TimingReplay.py VALIDATION.md Xonar.ps1 profiles.csv
""".split()] + ["SECURITY.md"]
files = ["restore.cmd", "run-patch.cmd"] + ["patcher/" + f for f in (
    "Start.ps1", "Xonar.ps1", "profiles.csv", "LICENSE.txt", "GUIDE.md", "RECOVERY.md")]


def require(ok, reason):
    if not ok:
        raise SystemExit(reason)


def git(*args):
    return subprocess.check_output(['git', *args], cwd=root)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def build():
    content = {f: (root/f).read_bytes() for f in sources}
    reviewed = {**content, 'README.md': (root/'README.md').read_bytes(), 'LICENSE': (root/'LICENSE').read_bytes()}
    require(reviewed['LICENSE'] == content['patcher/LICENSE.txt'], 'License mismatch')
    require(reviewed['LICENSE'].startswith(b'BSD 3-Clause License') and b'BSD-3-Clause' in reviewed['README.md'], 'Wrong license')
    for f, data in reviewed.items():
        require(data == git('show', ':' + f), 'Stage reviewed file first: ' + f)
        require(data == git('show', 'HEAD:' + f), 'Commit reviewed file first: ' + f)
    for _, rates in [('Delay requested', [44100,48000,96000,192000]), ('Unchanged timing', [32000,64000,88200,176400])]:
        values = [f'{rate / 1000:g}' for rate in rates]
        text = ', '.join(values[:-1]) + ' and ' + values[-1] + ' kHz'
        for doc in ('README.md', 'patcher/GUIDE.md', 'patcher/VALIDATION.md'):
            require(text in reviewed[doc].decode(), 'Rate list mismatch: ' + doc)
    start = content['patcher/Start.ps1'].decode()
    engine = content['patcher/Xonar.ps1'].decode()
    def validator(script):
        return script.split('function Test-RecordShape(', 1)[1].split('\n}', 1)[0]
    require(validator(start) == validator(engine), 'Record validation differs between launcher and engine')
    launcher = content['run-patch.cmd'].decode()
    require("$releaseId='" + version + "'" in engine and version in launcher, 'Version mismatch')
    for f in ('Start.ps1', 'Xonar.ps1', 'profiles.csv'):
        pin = digest(content['patcher/'+f]).upper()
        if f != 'profiles.csv':
            require(f + "'='" + pin + "'" in launcher, 'Launcher hash mismatch')
        if f == 'Start.ps1':
            require('-StartPin ' + pin in launcher, 'Elevation pin mismatch')
        else:
            require(pin in start, 'Protected copy pin mismatch')
    engine_hash = digest(content['patcher/Xonar.ps1'])
    require(('SHA-256 for this guided package is `'+engine_hash+'`') in content['patcher/GUIDE.md'].decode(), 'Guide hash mismatch')
    for f in ('README.md', 'patcher/GUIDE.md'):
        doc = reviewed[f].decode()
        require('refs/heads/' not in doc and 'main.zip' not in doc and
                '/raw/refs/tags/'+tag+'/downloads/'+name+')' in doc and
                '/blob/'+tag+'/downloads/'+name+'.sha256)' in doc, 'Wrong download: '+f)
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, 'w') as z:
        for f in sorted(files):
            data = content[f]
            info = zipfile.ZipInfo(f)
            info.create_system = 0
            info.external_attr = 32
            z.writestr(info, data)
    return buf.getvalue()


if __name__ == '__main__':
    require(sys.argv[1:] in ([], ['--build'], ['--public-check']), 'Expected --build, --public-check or no arguments')
    payload = build()
    folder = root/'downloads'
    archive = folder/name
    checksum = folder/(name+'.sha256')
    line = (digest(payload)+'  '+name+'\n').encode()
    if sys.argv[1:] == ['--build']:
        require(not git('tag', '--list', tag), 'Tag already exists. Use a new version.')
        folder.mkdir(exist_ok=True)
        archive.write_bytes(payload)
        checksum.write_bytes(line)
    require(archive.read_bytes() == payload and checksum.read_bytes() == line, 'Release bytes or checksum mismatch')
    if sys.argv[1:] == ['--public-check']:
        evidence = root / 'release-evidence' / (tag + '.md')
        require(evidence.is_file(), 'Public release blocked: missing live evidence for ' + tag)
        record = evidence.read_bytes()
        require(not git('ls-files', 'release-evidence'), 'Keep local evidence outside the distribution')
        require(digest(payload) in record.decode().lower(), 'Evidence is for a different ZIP')
        checklist = (root/'patcher/RELEASE.md').read_text(encoding='utf8').split('## Live release checklist')[1].split('## Review the distribution')[0]
        items = [x[6:] for x in checklist.splitlines() if x.startswith('- [ ] ')]
        require(len(items) >= 8 and all('- [x] ' + x in record.decode() for x in items), 'Live checklist incomplete')
        for f in (archive, checksum):
            require(git('show','HEAD:downloads/'+f.name)==f.read_bytes(), 'Commit release files first')
    if git('tag', '--list', tag):
        for f in (archive, checksum):
            require(git('show', tag+':downloads/'+f.name) == f.read_bytes(), 'Published tag mismatch')
    print(tag, line.decode().strip())
