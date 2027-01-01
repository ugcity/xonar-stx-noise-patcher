# Contributor guide

Use a source checkout for these checks. The user ZIP excludes contributor tools. For a single installed driver or extracted package, start with the [read-only compatibility check](GUIDE.md#read-only-check). See [validation and limitations](VALIDATION.md) for the scope of each test.

## Check the double-click launcher

Keep the SHA-256 values for `Start.ps1` and `Xonar.ps1` in `run-patch.cmd` synchronized with the exact reviewed script bytes. Preserve the committed line endings. The launcher also verifies the engine and profile table independently.

On a Windows test PC already using unmanaged `RemoteSigned` with an NTFS temporary folder, open PowerShell 7.4+ x64 in `patcher`. Run the following command with Python optimization disabled.

```powershell
python .\StartupTests.py "$PSHOME\pwsh.exe"
```

This test uses harmless temporary script copies and Internet zone marks. It verifies the production hash values before substituting test files. Check for a real initial PowerShell rejection, successful approval, a second launch without a prompt, cancellation, hash mismatches and stricter policy simulations. Leave system policy unchanged. Test an actual GitHub download separately before a release.

## Prepare the inputs

Use a standard user account on Windows 11 x64 with 64-bit PowerShell 7.4 or later. Work in a fresh copy of the source. Keep all driver files and reference builds outside the repository. No installation, administrator rights, audio output or boot changes are required.

Create a local JSON object with one property per `Profile` in [profiles.csv](profiles.csv). Each property needs absolute paths to three trusted files.

| Field | Required file |
|---|---|
| `sys` | Original x64 driver from the matching vendor package |
| `inf` | Original INF for the same package and card |
| `ref` | Independently retained unsigned reference build for that profile |

This example shows the structure for one entry. Replace each placeholder with a full path, using forward slashes or escaped backslashes in JSON. Supply all eight profiles before running the suite. Keep the JSON file private.

```json
{
  "ASUS_STX": {
    "sys": "<absolute path to cmudaxp64.sys>",
    "inf": "<absolute path to XonarSTX.INF>",
    "ref": "<absolute path to ASUS_STX-unsigned.sys>"
  }
}
```

## Verify the profiles and rollback logic

Open PowerShell in the source `patcher` folder. Run `.\Launcher.Tests.ps1` there first. Expect a final PASS line and no exceptions. The launcher tests need no external fixtures. Provide the JSON path without surrounding quotes. Run the following checks in the same session. Expected refusal cases may print warnings. Investigate any exception or missing pass result before continuing.

```powershell
$ErrorActionPreference = 'Stop'
$fixtures = Read-Host 'Full path to the local fixture JSON'
$set = Get-Content -LiteralPath $fixtures -Raw | ConvertFrom-Json
$rows = Import-Csv .\profiles.csv
if ($rows.Count -ne 8 -or (Compare-Object $rows.Profile $set.PSObject.Properties.Name -CaseSensitive)) {
    throw 'The fixture keys must match the eight profiles'
}
.\Pairs.ps1 -FixtureFile $fixtures
foreach ($row in $rows) {
    .\Lifecycle.ps1 -FixtureFile $fixtures -Case $row.Profile
}
```

Expect eight profile passes and thirteen PASS lines for each lifecycle run. These tests simulate service and file operations. They cannot validate a live installation or emergency recovery.

## Replay the mixer and timing code

Use Python with optimization disabled and NumPy, pefile, Unicorn and Capstone installed. Record the tool versions and script hashes locally. Run the timing replay for all eight profiles and the gain replay for one representative of each distinct driver binary. The following block creates unsigned SYS files next to the patcher. Use a fresh directory for each run because `Build` refuses to overwrite a file.

```powershell
$set = Get-Content -LiteralPath $fixtures -Raw | ConvertFrom-Json
python -c "import platform,numpy,unicorn,pefile,capstone;print(platform.python_version(),numpy.__version__,unicorn.__version__,pefile.__version__,capstone.__version__)"
if ($LASTEXITCODE) { throw 'Missing dependencies' }
Get-FileHash .\GainReplay.py, .\TimingReplay.py -Algorithm SHA256
foreach ($id in $set.PSObject.Properties.Name) {
    $pkg,$card = $id.Split('_')
    $pair = $set.$id
    .\Xonar.ps1 -Action Build -Card $card -Package $pkg -DriverFile $pair.sys -InfFile $pair.inf
    $tests = @('TimingReplay.py')
    if ($id -in 'ASUS_STX','ASUS_STXII','Uni181a_STX') { $tests += 'GainReplay.py' }
    foreach ($test in $tests) {
        python $test $id $pair.sys ".\$id-unsigned.sys"
        if ($LASTEXITCODE) { throw "Replay failed for $id" }
    }
}
```

Check the input and output digests against [profiles.csv](profiles.csv). Record tool versions, script hashes and full output locally.

| Scope | Expected coverage |
|---|---|
| Each distinct binary | 192 gain conditions including 160 stock surge checks, 288 stereo cases and 32 ordering groups |
| Each card and package profile | Seven timing runs covering eight rates each |

Any failed check blocks release preparation. Passing offline tests establishes only the behavior covered by the model.

## License

The [BSD 3-Clause License (BSD-3-Clause)](LICENSE.txt) covers the project's original code and documentation. Third-party drivers, tools and libraries retain their own licenses.

Verify an earlier ZIP from its exact release tag. A later change to the license does not change an existing ZIP.

Keep the repository's `LICENSE` and the guided package's `patcher/LICENSE.txt` identical. Commit the reviewed source, README and matching licenses before you build. From the repository root, run `git diff --no-index -- LICENSE patcher/LICENSE.txt`. Expect no output and exit code 0. The guided ZIP includes the license under `patcher`.

## Versioned package

Commit the reviewed source, README and matching licenses before you build. From the repository root, run `python patcher/Package.py --build` for a new artifact and `python patcher/Package.py` to verify it. Check the displayed version, release tag, both startup pins and published digest. The versioned ZIP in `downloads` is the download artifact. The separate checksum covers that ZIP only. Never reuse a published tag for changed bytes. Keep all previous tags intact.

## Live release checklist

These checks are for maintainers. Keep each review private. Record the commit, ZIP SHA-256, Windows build and profile. Repeat affected checks when the package changes.

- [ ] In a disposable VM, verify UAC approval, refusal, alternate administrator credentials, protected folder access and interrupted setup.
- [ ] Verify Test Mode with absent, off and on settings. Test interrupted changes and encrypted Windows startup. Verify the recovery environment uses the correct boot entry.
- [ ] With a restorable backup, rehearse offline registry recovery. Perform a full restore from a simulated startup failure.
- [ ] Disconnect all listening devices. On an ASUS STX, test idle and busy device restart, timeout, reboot fallback, elevated inventory, restore and automatic cleanup. Record the Memory Integrity setting.
- [ ] Repeat the cycle on STX II and each supported UNi driver and service arrangement. Exclude unverified profiles from general availability.
- [ ] Test interruptions during signing, driver selection and restore. Verify the repair backup, failed verification and cancellation.
- [ ] Verify the distribution on a clean Windows account. Compare its SHA-256 with the release record. Check archive contents and all links. Publish the tagged package and matching README together.
- [ ] Before any noise-reduction claim, compare original and patched outputs with protected measurement equipment. Do not use listening devices.

Keep the completed checklist in the ignored local file `release-evidence/v1.0.0.md`. Include the ZIP SHA-256. Change `[ ]` to `[x]` only for completed items. Before changing repository visibility, run `python patcher/Package.py --public-check`. This checks the local checklist and committed distribution. It cannot verify the evidence or change repository visibility.

## Review the distribution

1. Inspect `git status --short`, `git ls-files` and the history intended for distribution. Verify the destination, permissions and redistribution rights. Keep vendor packages, generated drivers, local fixtures, machine details, recordings, certificates and keys out of every revision and archive.
2. Review the patcher, profile table, assembly sources, offline tests, Markdown guides and Git metadata. Check every documented hash, file name and link against the release commit.
3. Extract the versioned ZIP into a fresh folder. Verify both launchers and the six files under `patcher` against the commit. The ZIP must contain only the two launchers, two PowerShell scripts, profile table, two user guides and license. Run the automated checks from the corresponding source checkout.
4. In the release notes, identify the exact version and supported profiles, summarize the changes and limits, link the download, license and recovery instructions, and state the isolation requirements. Use a prerelease designation for experimental builds.
5. Verify the published download, documentation links and file contents. If publishing a separate checksum, identify the exact artifact it covers. GitHub-generated archives and independently packaged ZIP files can differ even when their extracted files match.
