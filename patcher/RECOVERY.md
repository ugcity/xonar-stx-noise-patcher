# Recover the original Xonar driver

**Keep this guide and [profiles.csv](profiles.csv) accessible from another device.** Save the matching patcher release and original driver package before staging. Disconnect every audio output and turn off playback and monitoring. Keep them disconnected throughout recovery.

Before installation, record the package, card, service, original `ImagePath`, original file hash, patched driver filename and prior Test Mode setting. The `Service`, `Original` and `Trial` columns in the profile table are different values. A filename alone cannot identify the service.

| Situation | Where to start |
|---|---|
| Windows starts | [Restore from Windows](#restore-from-windows) |
| Staging or cleanup failed | [Interrupted installation](#interrupted-installation) |
| Windows will not start | [Startup failure](#startup-failure) |

## Restore from Windows

If setup cannot list the drivers in use, keep the patch files. Close audio applications. Use the guided launcher again with administrator approval. If the check still fails, leave the original file and the patch files in place. Do not delete files based on a restart time alone. If setup selected the original driver and verified the file, you can restart with that driver. Check the [Test Mode setting](#test-mode-recovery) first.

Double-click **`restore.cmd`** in the parent folder and approve the Windows administrator prompt. The startup window closes. Continue in the administrator window. If even a normal double-click runs as administrator (for example, in a recovery account with UAC disabled), use the manual PowerShell instructions below. Confirm restoration of the original driver. After verification, you can also undo a [recorded Test Mode change](GUIDE.md#what-happens-to-test-mode). Have your BitLocker recovery key available if applicable. The launcher attempts one sound card restart. After setup verifies the original driver, it removes the matching patch files and installation record automatically. If the reload is unconfirmed, leave the files in place and choose **Restart** when prompted. Changing Test Mode also requires a Windows restart. To finish pending cleanup, open **`restore.cmd`** for removal or **`run-patch.cmd`** to reinstall.

You can use this launcher to cancel after enabling Test Mode even if you never installed the patch. If the boot change was interrupted, retry `restore.cmd`. If the record is missing or mismatched, do not guess the prior setting or edit the record. Compare against your saved settings and the [manual boot instructions](GUIDE.md#1-review-the-boot-settings). Never switch off Test Mode while the patched driver is selected. If guided driver recovery fails, use the manual steps below.

Use elevated 64-bit PowerShell 7.4+ in the folder containing `Xonar.ps1` for the release that installed the patch (`patcher` in a guided download). Enter the exact package and card from the saved profile, even if several profiles use the same driver file.

```powershell
$pkg = Read-Host 'Original package (ASUS, Uni180a, Uni180b or Uni181a)'
$card = Read-Host 'Original card (STX or STXII)'
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

Verify the selected profile before restoring. If the service points to an unknown file or the stock driver has changed, stop and use the verified backup or original installer.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Restore
```

`Restore` changes the next driver load. The current driver can remain active. Restore the prior Test Mode setting manually and choose **Restart**. Reopen elevated PowerShell in the same folder and repeat the first block to select the profile and inspect `Status`. Then run the following check.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Check
```

Require a running stock service, matching original path and hash, healthy device, correct Test Mode setting and a boot after `RestoreUtc` when recorded. A patch file may remain until cleanup. Only after verification, run the following commands.

```powershell
.\Xonar.ps1 -Package $pkg -Card $card -Action Clean
.\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
```

Expect `STOCK CONFIGURED` without leftovers. The stock driver can still produce loud noise.

## Test Mode recovery

> [!WARNING]
> Use the boot commands in this section **only after the installed Windows system starts**.
> **Do not run these commands in Windows Recovery.** The `{current}` entry there can refer to the recovery environment.
> If Windows cannot start, follow [Startup failure](#startup-failure).

The two recovery results are separate. If the original driver was verified but the boot change failed, leave that driver selected. Check boot settings before restarting and retry `restore.cmd`. It can offer Test Mode recovery without a detectable card, provided all present supported services have recognized stock paths. A boot-only success does not confirm that driver cleanup finished.

- **BitLocker** can request a 48-digit recovery key after a change to Test Mode. If the Windows drive is encrypted or you are not sure, make sure you can get the key without this PC. Turning off Test Mode can prevent other test-signed drivers from loading.
- **Already off or unset** on the same entry means the launcher can clear its record without rewriting that entry. A legacy or interrupted record may require `UNDO`. Only confirm if you verified the prior state and know other drivers do not need Test Mode.
- **Different boot entry** means the launcher leaves both entries alone. Save the previous ID and setting. Prefer returning to that Windows entry for recovery. Type `RETIRE` only after verifying the old entry is handled separately. This forgets the record and cannot disable Test Mode on another entry.
- **Manual check** in an administrator Command Prompt uses `bcdedit /enum {current} /v`. Compare the loader ID and `testsigning` against your saved original settings. If the original was explicitly off, the matching entry currently has Test Mode on, and the original driver is selected, use `bcdedit /set {current} testsigning off`. If originally absent, use `bcdedit /deletevalue {current} testsigning` instead. Recheck the entry before restarting. Leave pre-existing Test Mode on. When uncertain, stop. See [Microsoft's Test Mode documentation](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/the-testsigning-boot-configuration-option).

## Sound card restart timeout

Setup waits up to 90 seconds for Windows to restart the sound card. It does not stop the Windows device utility. On timeout, setup tries to select and verify the original driver path. It keeps the patch files. The driver in memory can differ from the selected file.

1. Keep all listening devices disconnected. Leave the card installed.
2. Read the final message. Do not start another copy of setup.
3. If setup cannot verify recovery, **do not restart Windows**. Do not run either launcher while a restart can still be pending. Open PowerShell 7 x64 as administrator in the verified `patcher` folder. Set the [saved profile](GUIDE.md#read-only-check). Use only these manual commands. They do not request a device restart.

   ```powershell
   .\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
   .\Xonar.ps1 -Package $pkg -Card $card -Action Restore
   .\Xonar.ps1 -Package $pkg -Card $card -Action Status | Format-List
   ```

   Check that `Configured` is the recorded original path and `StockHashOK` is true. If either check fails or a command stops responding, stop here. Keep all files. If both checks pass, check Test Mode separately before restarting.
4. After setup or the manual checks confirm the original path, select **Start → Power → Restart**.
5. After you sign in, double-click `restore.cmd`. Setup checks the loaded driver before cleanup.
6. Check Test Mode separately. A timeout does not turn it off.

## Damaged installation record

If the installation record is unreadable, restore can still select the original driver. Keep the card installed and all patch files in place. If setup confirms the original path, restart Windows. Open `restore.cmd` again.

For invalid JSON, missing fields or invalid dates or hashes, setup checks the installation record. If a patch file remains, it must be the only matching signed patch file. It verifies the original file, device, running service, loaded image and signed patch contents. Ambiguous files, unexpected bytes, a different profile or a pending signing file block repair. If an earlier repair removed the file, setup can remove only the damaged record after the original driver passes all checks. Keep the files and get help if setup cannot verify them.

1. Compare the displayed original SHA-256 with the [profile table](profiles.csv).
2. If a patch file remains, check its name and SHA-256 against your installation records.
3. If you cannot confirm the displayed information, press **Enter** to cancel.
4. To authorize this repair, type **REPAIR**. Setup saves the original record as a new `XonarTrial03Backup_<id>` value in the same service key. It verifies the backup before it removes the matching patch file and damaged record.
5. Check for **Cleanup complete**. Keep the backup for diagnosis.

This confirmation applies only to damaged records. Normal verified restore still removes the files automatically.

## Files after an interruption

An interrupted administrator session can leave a folder named `XonarSetup-<32 hexadecimal digits>` under Program Files. Leave it in place if you cannot verify it. After recovery, close setup. Check that the folder is not a link and contains only copies of `Start.ps1`, `Xonar.ps1` and `profiles.csv` from your verified package. Compare their SHA-256 values. If they match, an administrator can remove those exact files and then the empty folder. Do not run scripts from that folder.

After Test Mode recovery, an empty `HKLM\SOFTWARE\XonarSTXNoisePatcher` key can remain. Leave it in place. It does not control Test Mode.

## Interrupted installation

If signing stops, check the Windows date, time and time zone. If setup confirms that the original driver is selected, open `restore.cmd` and confirm cancellation of the interrupted installation. Setup checks the saved record, the signature and the file contents before it removes a signed copy. The manual command is `-Action CancelPreparation` with the matching card and package.

If a file is unknown, setup shows the path and SHA-256. Only type `REMOVE` followed by a space and the full displayed hash if you can identify the exact file. Otherwise, press Enter and keep the file. If a certificate remains, follow the certificate checks below.

To reinstall immediately, decline the separate offer to turn off Test Mode. Open `run-patch.cmd` after cleanup. A signing error alone does not require a Windows restart or a new SDK installation.

- If the service was redirected or a saved installation record exists, run `Restore` and restart as above, even if the path already points to the original. When a record is damaged, `Restore` can still return an exact patched driver path to the verified original. Preserve the record for review if `Status` or `Clean` refuses it.
- The pending filename is the complete `Trial` name with `.pending.sys` appended. `Clean` can handle a recorded file that is missing. It refuses a recorded file with a changed hash. If there is no record, confirm removal only when the printed path and hash identify a known leftover from this installation.
- If signing was interrupted, check **Local Computer → Personal** and the computer and user **Intermediate Certification Authorities** stores. Setup saves a unique `CN=Xonar local trial <GUID>` subject before creating the certificate. Use the exact subject and thumbprints shown by `restore.cmd`, or the original thumbprint printed by `Stage`. Use the same administrator account as setup. Check the original account separately if you changed accounts. In `certlm.msc` check Personal and Intermediate Certification Authorities. In `certmgr.msc` check Intermediate Certification Authorities. Open the certificate and compare Details → Subject and Thumbprint. For the verified temporary private certificate only, use elevated PowerShell `Remove-Item -LiteralPath "Cert:\LocalMachine\My\<verified-thumbprint>" -DeleteKey` after replacing the placeholder. Delete verified matching public copies in the corresponding console. Retry `restore.cmd`. It retains the signing journal while any matching certificate is found. Remove only that temporary identity, its private key and matching copies. If uncertain, seek assistance. Never share a private key or delete the original driver.

## Find the Windows installation

Use this section from **Windows Recovery → Troubleshoot → Advanced options → Command Prompt**. These commands use Command Prompt syntax. Have the correct BitLocker recovery key available. Use a current, restorable backup. Stop if the Windows volume is locked or ambiguous.

Run these commands to list volumes and exit DiskPart. Drive letters can change each time recovery starts.

```text
diskpart
list volume
exit
```

Enter the Windows volume letter with a colon and no trailing backslash. Then enter just the service name and stock filename from the saved row in `profiles.csv`. Use only the listed values. Do not enter the patched driver filename here.

```text
set "OSVOL="
set "SVC="
set "STOCK="
set /p "OSVOL=Windows drive letter followed by a colon: "
set /p "SVC=Service column: "
set /p "STOCK=Original column including .sys: "
echo %OSVOL% %SVC% %STOCK%
```

Confirm all three values before continuing. Verify that the expected user profiles, driver and SYSTEM hive belong to the correct installation. Do not use the recovery tools volume as the Windows installation.

```text
dir /a "%OSVOL%\Users"
dir /a "%OSVOL%\Windows\System32\drivers\%STOCK%"
dir /a "%OSVOL%\Windows\System32\config\SYSTEM"
```

After you verify the volume and files, return to [emergency repair](#emergency-repair-only).

## Startup failure

Try **Troubleshoot → Advanced options → Startup Settings → Safe Mode**. If the matching PowerShell release is available, use [Restore from Windows](#restore-from-windows). Otherwise an experienced administrator can use Registry Editor under `HKLM\SYSTEM\CurrentControlSet\Services`. Verify the stock file first. Change only the matching service's `ImagePath` from the exact recorded patched driver path back to the saved expandable string.

If Safe Mode is unavailable, consider System Restore or the verified backup. Offline repair can prevent Windows from booting if the wrong hive, service or path is edited.

## Emergency repair only

**This section edits the installed registry.** Use a fresh recovery session. First [find the Windows installation](#find-the-windows-installation) and set `OSVOL`, `SVC` and `STOCK`. Verify the original driver against a trusted backup. Stop if you cannot identify the correct original or have no saved service details.

Run one line at a time. After a successful load, always use the unload command below before leaving. If a check fails after loading, skip the edit and unload immediately.

```text
reg load HKLM\XonarRepair "%OSVOL%\Windows\System32\config\SYSTEM"
reg query HKLM\XonarRepair\Select
```

Require matching `Current` and `Default`. For `0x1` enter `ControlSet001` and for `0x2` enter `ControlSet002`. Stop and unload if uncertain.

```text
set "CS="
set /p "CS=Verified control set name: "
reg query "HKLM\XonarRepair\%CS%\Services\%SVC%" /v ImagePath
echo \SystemRoot\system32\drivers\%STOCK%
```

Proceed only if the queried value is the **exact patched driver path** for this profile and the echoed replacement exactly matches the **saved original path**. If the original is already selected, skip the edit. Never put a recovery drive letter in the service path.

```text
reg add "HKLM\XonarRepair\%CS%\Services\%SVC%" /v ImagePath /t REG_EXPAND_SZ /d "\SystemRoot\system32\drivers\%STOCK%" /f
reg query "HKLM\XonarRepair\%CS%\Services\%SVC%" /v ImagePath
```

Verify the saved original path and expandable-string type. Unload the hive even if the edit or verification failed.

```text
reg unload HKLM\XonarRepair
```

Confirm that unloading succeeded. If verification failed, seek help before further changes. After a successful manual repair, restart into Windows. Run `Restore` with the matching release and profile to record recovery, return boot settings to their prior state and restart again before [verification and cleanup](#restore-from-windows).

---

This document is available under the [BSD 3-Clause License (BSD-3-Clause)](LICENSE.txt).
