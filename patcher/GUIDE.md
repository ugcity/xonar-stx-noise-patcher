# Xonar STX Noise Patcher guide

## Quick start

> [!WARNING]
> **Disconnect headphones, speakers and amplifiers before you start.**
> Turn off monitoring. Keep outputs disconnected during installation and recovery.
> Loud noise can still occur and can damage your hearing.

If **Secure Boot State** in Windows System Information is on, unavailable or unknown, stop. Setup requires a confirmed off state. Do not turn off Secure Boot to use the patcher.

This patch targets sudden sustained noise on the STX and STX II when audio opens or changes sample rate, plus a separate brief volume surge at playback startup. **This patch may not fix the problem. Sudden, very loud noise is still possible.**

1. Extract the whole guided ZIP to a new folder. Double-click `run-patch.cmd` in the parent folder. Read the [startup checks](#startup-checks) if prompted to approve downloaded scripts. Approve the Windows administrator prompt after startup checks. The launcher detects the card and validates the driver. If the installed files match two identical packages, select the one you installed. Press Enter at the Test Mode or patch prompt to exit without changing the driver.
2. The patched driver could prevent Windows from starting. Before staging, read [recovery](RECOVERY.md), save the profile details off the PC, read the startup recovery steps and review [boot requirements](#1-review-the-boot-settings). Test Mode is a separate decision. If off, choose **Y** to enable it. Secure Boot must already be off. When setup confirms the change, **the patch is not installed yet**. Choose **Start → Power → Restart**.
3. **After signing back in, double-click `run-patch.cmd` again.** Setup does not resume automatically. Close audio apps and disconnect listening devices. To install the patch, check the card and driver shown, type **`install`** and press Enter. Record the original path, certificate thumbprint and expiry. Setup tries to restart the Xonar automatically. If it requests a Windows restart, choose **Restart** and sign back in.
4. Open `run-patch.cmd` to verify the patch. A successful check displays **Installation successful** without a restore prompt. New certificates expire 10 years from signing. The displayed expiry belongs to the installed driver. There is no automatic rollback. To roll back, open `restore.cmd`, confirm driver restoration and decide separately whether to revert Test Mode. After setup verifies the original driver, it removes the matching patch files and installation record automatically. If a Windows restart is requested, restart and reopen `restore.cmd` for any remaining cleanup. If any step fails, use [recovery](RECOVERY.md).

### Sound card restart

The guided scripts try one restart of the verified Xonar device. This interrupts audio and could produce loud noise. Setup checks the loaded driver paths before and after the change, the device identity and health, the service and the signed file. Windows can refuse a device restart or continue using the earlier driver. If Windows requires a restart, follow the instructions on the screen. If the sound card fails to start, setup tries to select the original driver again. If setup cannot verify the loaded driver after a Windows restart, keep both files in place. Read [recovery](RECOVERY.md). An unexpected configuration error requires [recovery](RECOVERY.md) first.

A successful device restart can avoid rebooting for the driver change. Test Mode changes always require restarting Windows. The manual Stage and Restore commands below retain the Windows restart procedure.

### Replace an earlier signature

Setup cannot extend a certificate already embedded in a signed driver. Running `run-patch.cmd` on a verified installation only checks it. To get the new certificate, reapply the patch. Keep the original ASUS or UNi driver installed. Save your work and the recovery instructions first.

1. Extract the v1.0.0 ZIP into a new folder. Open `restore.cmd` and confirm restoration of the original driver. If you are reapplying immediately, decline the separate prompt to turn off Test Mode.
2. Restart Windows if requested. Open **`run-patch.cmd`**. If you still have cleanup pending, choose **Y** at **Finish cleanup and continue installation?** This removes the verified old patch files and record. Press Enter to stop without cleanup.
3. Setup continues in the same window. Confirm the card and driver, then type `install` when prompted. Restart Windows if prompted. If Test Mode was turned off, follow the separate Test Mode and restart instructions first.
4. Open `run-patch.cmd` again. Verify **Installation successful** and a local expiry date about ten years away.

If any check fails, stop and follow [recovery](RECOVERY.md). If removing the patch instead, restore the previous Test Mode setting when offered. The longer certificate lifetime does not change the requirement for Test Mode or guarantee future driver compatibility.

### What happens to Test Mode?

The launcher checks the current Windows boot entry before editing it. If you approve enabling Test Mode, it records the driver profile, boot entry ID and previous setting under `HKLM\SOFTWARE\XonarSTXNoisePatcher` in `TestModeV1`. The setting takes effect after a restart. The driver requires separate approval afterward.

To cancel even before staging, open `restore.cmd`. Reverting Test Mode checks all present supported services for recognized original paths. It also works after removing the card. Unknown paths block the change. If Test Mode was already on before setup, setup does not claim it. An interrupted or older record can require an additional typed confirmation. If other test drivers now depend on it, decline the change. Declining keeps the record for later. For a failed or interrupted change see [recovery](RECOVERY.md).

## Launcher requirements

Keep the [versioned ZIP](https://github.com/ugcity/xonar-stx-noise-patcher/raw/refs/tags/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip) and verify the [published SHA-256](https://github.com/ugcity/xonar-stx-noise-patcher/blob/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip.sha256) using `Get-FileHash .\xonar-stx-noise-patcher-1.0.0.zip`. Do not mix releases. Start from a normal, local folder by double-clicking. Do not use **Run as administrator**. Both launchers request administrator approval at startup, including for status checks. The initial window closes as the administrator window opens. Follow all setup prompts and read the final result there. The first window closing means only that Windows started the session. If the administrator window never appears or disappears without a result, do not assume success. Check the installation with the [administrator status check](#check-a-patched-or-restored-driver) and see [recovery](RECOVERY.md) if a change was interrupted. To check a driver without starting an administrator session, use the [manual check](#read-only-check). The launcher checks the three required files against pinned hashes in a temporary folder restricted to Administrators and SYSTEM under Program Files. It removes the working copies afterward. This protects the handoff. It cannot authenticate a modified launcher.

The guided package keeps project scripts, profiles and documentation inside `patcher`. Microsoft tools are installed separately on Windows. The launcher offers installation only with your consent. It does not accept agreements on your behalf. Use the normal Windows prompts to review them.

- **PowerShell.** The launcher checks the standard x64 installation and the Windows app alias. If needed, it offers the [Microsoft PowerShell desktop MSI through WinGet](https://learn.microsoft.com/en-us/powershell/scripting/install/install-powershell-on-windows#install-powershell-using-winget). If no compatible MSI is available through WinGet, use Microsoft's PowerShell 7.6 x64 MSI or a supported installation of 7.4 or later. Prefer a machine-wide installation for recovery from Safe Mode and elevation with a different account. A per-user Store installation may be unavailable to that account.
- **Signing tools.** For a new installation, clear the default features and select **only Windows SDK Signing Tools for Desktop Apps** in the [Microsoft Windows SDK](https://developer.microsoft.com/windows/downloads/windows-sdk/) installer. If the SDK is already installed, keep the features you use and add only the signing tools. The patcher verifies the Microsoft signature on the [x64 SignTool executable](https://learn.microsoft.com/en-us/windows/win32/seccrypto/signtool). If Windows PKI cmdlets are missing, repair the Windows PKI module before retrying.
- **No verified WinGet.** Elevated setup only runs a verified Microsoft WinGet installation under Program Files. Use the Microsoft links above for any missing dependencies, then double-click `run-patch.cmd` again. The read-only file comparison requires only PowerShell.

## Startup checks

If you previously saw **Start.ps1 is not digitally signed**, extract the current [guided ZIP](https://github.com/ugcity/xonar-stx-noise-patcher/raw/refs/tags/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip) to a new folder and double-click `run-patch.cmd`. You can keep an existing compatible PowerShell installation.

On Windows, [RemoteSigned](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies) can block unsigned PowerShell scripts with an Internet download mark. The launcher checks `Start.ps1` and `Xonar.ps1` against their SHA-256 values in `run-patch.cmd` before running either. These checks detect missing, changed or mixed files. They cannot authenticate a replacement ZIP that also changes `run-patch.cmd`. Review the source and verify that you downloaded from the project repository.

- **Unblock the listed scripts and continue?** If you trust the listed files, type `Y` and press Enter. The launcher uses Microsoft's [Unblock-File](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/unblock-file) on the named files only, verifies the result and continues under the existing policy. It leaves other files and the ZIP untouched. Pressing Enter alone cancels. A newly extracted folder may prompt again.
- **Unexpected file or changed hash.** Stop. Use a fresh, complete download. Keep the scripts together with their matching launcher.
- **Managed policy, AllSigned or Restricted.** The launcher cannot approve marked scripts under Group Policy. It stops on `AllSigned` or `Restricted`. Consult your administrator. It never changes execution policy or installs a trusted publisher.
- **Compatibility only.** Press Enter at the Test Mode or patch prompt. The Windows SDK and Test Mode are unnecessary for this check. Script approval does not authorize a driver change.

If startup stops before `Start.ps1` runs, that attempt made no driver changes and requires no restart. An existing patch from an earlier session may still be active. See [recovery](RECOVERY.md) if this happens during rollback.

## Manual operation

The remaining instructions describe the patcher from an x64 PowerShell window in the `patcher` folder. Use them for detailed checks, file-only work or manual recovery. Do not repeat a step the launcher already completed.

Use the manual commands only if you need them. The guided launchers handle device restarts and cleanup automatically.

[Compatibility](#compatibility) · [Read-only check](#read-only-check) · [Recovery](RECOVERY.md)

## How the patch works

The driver can request a 1 ms delay at **44.1, 48, 96 and 192 kHz**. The original timing stays in effect at **32, 64, 88.2 and 176.4 kHz**. The mixer starts with zero current gain. A brief volume surge can still occur. The patch does not correct clicks when you change the analog output or switch to or from 192 kHz.

Setup waits up to 90 seconds for the sound card to restart. See [restart recovery](RECOVERY.md#sound-card-restart-timeout) or [damaged installation record](RECOVERY.md#damaged-installation-record) if setup stops.

## Compatibility

Use **Windows 11 x64** and **64-bit PowerShell 7.4 or later**. Choose the exact package and card for every command. Only the following x64 driver files qualify.

| Driver package | `-Package` | `-Card` | INF version | Service | Installed original |
|---|---|---|---|---|---|
| [ASUS STX](https://www.asus.com/supportonly/xonar%20essence%20stx/helpdesk_download/) | `ASUS` | `STX` | 8.1.8.1823 | cmudaxp | cmudaxp.sys |
| [ASUS STX II](https://www.asus.com/supportonly/essence%20stx%20ii/helpdesk_download/) | `ASUS` | `STXII` | 8.1.11.5 | STXIIService | STXII.sys |
| UNi 1.80a R3 | `Uni180a` | `STX` | 8.1.8.1823 | cmudaxp | cmudaxp.sys |
| UNi 1.80a R3 | `Uni180a` | `STXII` | 8.1.8.1823 | cmudaxp | cmudaxp.sys |
| UNi 1.80b R3 | `Uni180b` | `STX` | 7.0.11.5 | cmudaxp | STXII.sys |
| UNi 1.80b R3 | `Uni180b` | `STXII` | 7.0.11.5 | STXIIService | STXII.sys |
| UNi 1.81a R2 | `Uni181a` | `STX` | 10.0.8.1825 | cmudaxp | cmudaxp.sys |
| UNi 1.81a R2 | `Uni181a` | `STXII` | 10.0.8.1825 | cmudaxp | cmudaxp.sys |

The ASUS packages are from the Windows 10 download pages. The patcher checks exact SYS and INF hashes, original bytes at each edit and the unsigned output hash. See [profiles.csv](profiles.csv) for the expected values. The ASUS STX and UNi 1.80a STX files are identical, so use the package you installed.

Installed checks also require a matching provider, driver version and one device on the selected service. The supported PCI device is `13F6:8788` with subsystem `835C1043` (STX) or `85F41043` (STX II). The Essence ST, other cards, 32-bit drivers and unlisted versions are unsupported. Stop on any mismatch. Never edit the profile to force a match.

## Read-only check

1. Extract the complete guided ZIP to a new folder. The archive contains scripts, a profile table, the license and user guides. Supply your own driver. No compilation, signing tools or Test Mode are needed for `Check`.
2. Open PowerShell 7 in the folder containing `Xonar.ps1`. Review the script and verify its origin before running it. Follow local execution policy. If a script is blocked, see [startup checks](#startup-checks).
3. Compare the script hash with the guided package value below. A matching hash helps detect changed bytes. Verify the source independently before granting administrator access.

```powershell
Get-FileHash .\Xonar.ps1 -Algorithm SHA256
```

The `Xonar.ps1` SHA-256 for this guided package is `26aace3a0aa77a6c00f4730095fe94259abc0cee0841f62c9511b9b692f14c73`.

**Set the profile in each new PowerShell window**, including after every restart. Enter the two values from the same table row. For example, enter `ASUS` followed by `STX` or `STXII` for the corresponding ASUS driver. Keep the same package, card and script version through cleanup.

```powershell
$pkg = Read-Host 'Package (ASUS, Uni180a, Uni180b or Uni181a)'
$card = Read-Host 'Card (STX or STXII)'
```

For an installed stock driver, run these read-only commands. If the device information requires elevated access, review the script before opening an administrator terminal.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Check
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

Check the printed profile and unsigned SHA-256 against [profiles.csv](profiles.csv). Look for `STOCK CONFIGURED`, a running service, and `True` for both `DeviceAndBindingOK` and `StockHashOK`. If an earlier patch is installed, use [restore.cmd](#replace-an-earlier-signature) first. If setup cannot verify the earlier record, keep the files and use the original release and its recovery guide. **For a compatibility check, stop here.**

### Check a patched or restored driver

After installation or restore, run `Status` in **PowerShell 7 x64 as administrator**. Use the verified package. Select the [same profile](#read-only-check) in that window. Do not run `Check` while the patched driver is selected. It requires the original driver path.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

If Windows cannot list the loaded drivers, keep the files. Confirm administrator access. If access is still unavailable, stop. Read [recovery](RECOVERY.md). A successful check does not guarantee safe playback.

### Optional file-only check and build

To inspect an extracted driver package without checking installed hardware, set the profile above and supply both files. Use `cmudaxp64.sys` for 1823 or 1825 and `STXII64.sys` for 11.5. Choose `XonarSTX.INF` or `XonarSTXII.INF` for the card. Some archive tools add suffixes to duplicate filenames. Keep those copies separate and let the hash checks identify the correct pair. Enter full paths without surrounding quotes.

```powershell
$sys = Read-Host 'Original x64 SYS path'
$inf = Read-Host 'Matching INF path'
.\Xonar.ps1 -Package $pkg -Card $card -Action Check -DriverFile $sys -InfFile $inf
```

Replacing `Check` with `Build` writes `<Package>_<Card>-unsigned.sys` beside the script and refuses to overwrite an existing file. Only these two actions accept file inputs. Neither verifies physical hardware in file mode. Never load the unsigned copy manually.

## Manual installation and restore

### Prepare for recovery

- Read [RECOVERY.md](RECOVERY.md). Save it, the profile table, the original driver package, the release and a restorable backup somewhere accessible without this PC. Record the original service path and the patched driver filename. Read the startup recovery instructions before proceeding.
- Save work, disconnect every output and turn off playback and monitoring. Do not update the driver or change the hardware while the patch is installed.
- Use elevated PowerShell 7.4+ for `Status` after a change, `Stage`, `Restore` and `Clean`. Staging also requires Windows PKI cmdlets and the Microsoft Windows SDK x64 SignTool. A standalone PowerShell installation can help if Store apps are unavailable in Safe Mode.

### 1. Review the boot settings

The patcher leaves Test Mode, Secure Boot, Memory Integrity, encryption and restarts under your control. Record the original settings. The manual procedure requires a restart after each driver change and after a change to Test Mode. Choose **Restart** each time because Fast Startup can preserve the previous kernel across shutdown.

- [Windows Test Mode](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/the-testsigning-boot-configuration-option) allows test-signed drivers system-wide. A watermark may appear. [BattlEye](https://www.battleye.com/support/faq/) and other anti-cheat software may refuse to run.
- `Stage` refuses to proceed with Secure Boot enabled or Test Mode inactive. Stop on protected or managed PCs. Keep Memory Integrity enabled. Boot changes can trigger [BitLocker recovery](https://learn.microsoft.com/windows/security/operating-system-security/data-protection/bitlocker/preboot-recovery-screen). Verify access to the correct recovery key from another device first.

Use the guided launcher to enable Test Mode if necessary. Restart Windows after the change. Repeat the [profile selection and installed checks](#read-only-check). Require the healthy stock result and `TestMode` set to `True`.

### 2. Stage a separate copy

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Stage
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

Check the displayed profile, type **`install`** and press Enter. Press Enter alone to cancel. `Stage` rebuilds from the installed original, signs a separate pending copy with a new non-exportable local certificate and verifies the signature and image. Record the printed thumbprint and expiry. The script requests removal of the temporary certificate, its key and matching intermediate copies. It adds no root trust. No shared certificate, private key or driver ships with this project.

The patcher records `XonarTrial03` on the service, renames the signed copy and changes `ImagePath` for the next load. It preserves the original SYS, INF and Driver Store package. New certificates expire 10 years from signing. Signatures are not timestamped. Restore the original driver before the certificate expires.

Before restarting, require `STAGED - RESTART REQUIRED`, the expected patched driver path, an empty `PendingHash` and `True` for `TrialIdentityOK`, `TrialHashOK` and `CandidateOK`. On any error or discrepancy, stop and use [recovery](RECOVERY.md) before restarting.

### 3. Restart and verify

Restart manually. Open PowerShell 7 x64 as administrator. Set the same profile again. Run **Status only** while the patched driver path is active.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

Expect `TRIAL CONSISTENT AFTER RESTART`, the expected patched driver path, the same three checks passing, a healthy device, active Test Mode and `LastBootUtc` later than `StageUtc`. Status compares files, recorded hashes, the signer, Windows configuration and boot time. It cannot confirm which instructions executed in memory. If a check fails, follow [recovery](RECOVERY.md).

### 4. Restore, restart and clean up

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Restore
```

`Restore` selects the original driver for the next load. The current driver can remain active. Select **Restart**. Use `restore.cmd` after cleanup if the launcher enabled Test Mode and you want to reverse that change. Set the same profile again.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
.\Xonar.ps1 -Package $pkg -Card $card -Action Check
```

Require the original path and hash, a healthy stock device, a known Test Mode setting and a boot after `RestoreUtc`. The suffix `/ TRIAL LEFTOVERS PRESENT` is expected if the trial copy remains. Only after these checks pass, run cleanup.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Clean
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

Expect `STOCK CONFIGURED` without leftovers. If anything differs, follow [the recovery guide](RECOVERY.md). The original driver can still produce the original noise.

## License

The [BSD 3-Clause License (BSD-3-Clause)](LICENSE.txt) covers this project's original code and documentation. The driver you supply, any patched copy of that driver and the Microsoft tools you install remain subject to their own terms.
