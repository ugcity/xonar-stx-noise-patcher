# Xonar STX Noise Patcher

**Version 1.0.0 · Windows 11 x64**

This patch targets two audio problems on the ASUS Xonar Essence STX and STX II.

- A sudden loud noise starts when an application opens an audio stream or changes the sample rate. The noise can continue until you restart Windows.
- The volume increases briefly at the start of playback.

The patch changes the timing of selected commands to the audio converter. It sets the initial mixer gain to zero. The mixer then increases the gain toward the requested level. Setup signs a separate copy of the driver on your PC. It keeps the original file for recovery.

[Download v1.0.0](https://github.com/ugcity/xonar-stx-noise-patcher/raw/refs/tags/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip) · [SHA-256 checksum](https://github.com/ugcity/xonar-stx-noise-patcher/blob/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip.sha256) · [Installation](#install-the-patch) · [Restore](#restore-the-original-driver) · [Emergency recovery](patcher/RECOVERY.md#startup-failure)

## Compatibility

Install the original driver before you use the patcher. The table shows the driver version in each installation file (`.inf`).

| Driver package | Essence STX | Essence STX II |
|---|---|---|
| ASUS | 8.1.8.1823 | 8.1.11.5 |
| UNi Xonar 1.80a R3 | 8.1.8.1823 | 8.1.8.1823 |
| UNi Xonar 1.80b R3 | 7.0.11.5 | 7.0.11.5 |
| UNi Xonar 1.81a R2 | 10.0.8.1825 | 10.0.8.1825 |

Setup checks the card, the driver file and the installation file against the [supported profiles](patcher/profiles.csv). The version number alone cannot identify a supported driver. Setup rejects other files and cards, including the Essence ST.

**Sample rates.** The driver can request a 1 ms delay at **44.1, 48, 96 and 192 kHz**. At **32, 64, 88.2 and 176.4 kHz**, the original timing stays in effect. See [how the timing change works](patcher/VALIDATION.md#sample-rate-timing).

## Known problems

| When it occurs | What you can hear |
|---|---|
| An application opens an audio stream or changes the sample rate | The original sustained noise can still occur. The patch cannot guarantee safe playback. |
| You switch between **Headphone** and **2 Speakers** in Xonar Audio Center | A click or a brief loud pulse can occur in either direction. The patch does not correct this problem. |
| You select **192 kHz** or change from **192 kHz** to another sample rate | You can hear a click during the change. The patch does not correct this problem. |
| Playback starts | A brief volume increase can still occur if playback starts before the driver updates the gain. The first few milliseconds can also sound quieter. |
| During stereo playback | The left and right channels can change places. The patch does not correct this reported problem. |

This release makes no claims about encoded S/PDIF passthrough, multichannel playback or expansion boards.

## Before you start

You need administrator access. In Windows **System Information**, check **Secure Boot State** under **System Summary**. **If the value is not Off, stop here.** Setup does not change Secure Boot or Memory Integrity.

**Windows Test Mode** lets Windows load the locally signed driver. It also lets other test-signed drivers load across the PC. This reduces system protection. Some games with anti-cheat software can stop working. [Review the boot requirements](patcher/GUIDE.md#1-review-the-boot-settings).

1. Back up the PC.
2. Save the [recovery guide](patcher/RECOVERY.md), [profile table](patcher/profiles.csv) and original driver package on another device.
3. If the drive is encrypted, make sure you can get your 48-digit BitLocker recovery key without this PC.
4. If you cannot determine the encryption status, prepare the key before you continue.
5. Read the [startup recovery steps](patcher/RECOVERY.md#startup-failure) before you make changes.
6. Close all audio applications.
7. Turn off audio monitoring.
8. Disconnect all listening devices from the sound card.

## Install the patch

### 1. Download and check the ZIP

1. [Download the v1.0.0 ZIP](https://github.com/ugcity/xonar-stx-noise-patcher/raw/refs/tags/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip).
2. Open PowerShell in the download folder.
3. Run this command.

   ```powershell
   Get-FileHash .\xonar-stx-noise-patcher-1.0.0.zip -Algorithm SHA256
   ```

4. Compare the result with the [published checksum](https://github.com/ugcity/xonar-stx-noise-patcher/blob/v1.0.0/downloads/xonar-stx-noise-patcher-1.0.0.zip.sha256).
5. If the values differ, stop. Do not run the files.

### 2. Start setup

1. Select **Extract All** in File Explorer.
2. Extract the ZIP into a new local folder.
3. Double-click **`run-patch.cmd`**. Do not select **Run as administrator**.
4. If Windows blocked the scripts, review the [download checks](patcher/GUIDE.md#startup-checks) before you unblock them.
5. Approve the Windows administrator prompt.
6. If setup asks for the driver package, select the package you installed.
7. Check the card name and driver version. Look for **Compatible**.

Setup requires PowerShell 7.4 or later for x64. It can offer to install PowerShell before the administrator prompt. See [software requirements](patcher/GUIDE.md#launcher-requirements) if a tool is missing.

### 3. Turn on Test Mode if necessary

If Test Mode is already on, go to [Install the patched driver](#4-install-the-patched-driver).

1. Read the Test Mode and BitLocker messages.
2. If you accept the risks, type **Y** at the Test Mode prompt.
3. Wait for **RESTART WINDOWS TO CONTINUE**.

**The patch is not installed yet.** A change to Test Mode requires a Windows restart. Windows can ask for the BitLocker recovery key.

1. Save your work.
2. Select **Start → Power → Restart**.
3. Sign in to Windows.
4. Double-click **`run-patch.cmd` again**.

### 4. Install the patched driver

If SignTool is already installed, skip steps 2 to 4.

1. At the patch prompt, type **Y** to continue.
2. When setup prompts you, open the Windows SDK installer.
3. For a new SDK installation, clear all default selections. For an existing installation, keep the components you use.
4. Add **only Windows SDK Signing Tools for Desktop Apps**.
5. Check the driver name under **Final approval**.
6. At `Type "install" to proceed:`, type **`install`** without quotation marks.
7. Press **Enter**.
8. Wait for the result. Keep the window open while Windows restarts the sound card.

### 5. Check the result

| Message | Action |
|---|---|
| **Installation successful** | The patched driver is selected. Save the certificate expiry date. Use `restore.cmd` if you want to remove the patch. |
| **Windows restart required** | Check which driver setup selected. Restart Windows as instructed. Open `run-patch.cmd` to verify the patch or `restore.cmd` to finish recovery. |
| **Setup stopped** or **Recovery incomplete** | Follow the [recovery instructions](patcher/RECOVERY.md) before you restart Windows. |

Setup never restarts Windows automatically. A successful installation confirms the driver checks. It does not establish that playback is safe. Restore the original driver before you remove the card or update its driver.

## Restore the original driver

Keep the card installed until setup shows **Cleanup complete**.

1. Close all audio applications.
2. Turn off audio monitoring.
3. Disconnect headphones, speakers and amplifiers.
4. Double-click **`restore.cmd`**.
5. Approve the Windows administrator prompt.
6. Confirm that you want to restore the original driver.

Setup checks which driver Windows loaded. If necessary, it tries to restart the sound card. **After verification, setup automatically removes the matching patch files and installation record.**

- If setup requests a Windows restart, leave the files in place. After the restart, open **`restore.cmd`** again. If cleanup fails, keep the files and the installation record.
- If setup previously enabled Test Mode, it offers to turn it off separately. A change requires a Windows restart. If another driver needs Test Mode, keep it on.
- If Windows cannot start, follow the [emergency recovery procedure](patcher/RECOVERY.md#startup-failure).

If the [sound card restart times out](patcher/RECOVERY.md#sound-card-restart-timeout), keep the files. If setup reports a [damaged record](patcher/RECOVERY.md#damaged-installation-record), use the separate repair procedure.

## Update an earlier installation

Setup creates a local signing certificate that expires after 10 years. A check does not extend the certificate. After expiry, setup cannot confirm a valid installation. Windows may refuse to load an expired driver. Setup does not restore the original driver automatically when the certificate expires.

To replace an earlier signature, follow the [reinstallation procedure](patcher/GUIDE.md#replace-an-earlier-signature). If an earlier installation stopped during signing, use the [interrupted installation procedure](patcher/RECOVERY.md#interrupted-installation).

## Project information

This independent project has no affiliation with ASUS. The ZIP contains no vendor drivers, signed driver copies, certificates or private keys.

[Detailed guide](patcher/GUIDE.md) · [Recovery guide](patcher/RECOVERY.md) · [Technical evidence](patcher/VALIDATION.md) · [Contributor guide](patcher/RELEASE.md)

## Support

See [how to report a problem](SECURITY.md). Do not share recovery keys or private signing files.

## License

The [BSD 3-Clause License (BSD-3-Clause)](LICENSE) covers the original project code and documentation. You can use, modify and redistribute them, including for commercial purposes.

- For source distributions, keep the copyright notice, all three conditions and the disclaimer.
- For binary distributions, include the same text in the documentation or other materials that you distribute.
- Do not use the copyright holder’s or contributors’ names to endorse or promote derived products without specific prior written permission.

The software comes without warranty. See the license for the full terms and limitation of liability.

Third-party licenses apply to the ASUS and UNi Xonar drivers, including locally patched copies. The [package license](patcher/LICENSE.txt) matches the current source.
