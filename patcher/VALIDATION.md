# Driver changes and limitations

The [profile table](profiles.csv) identifies eight card and package combinations. They use three distinct Windows x64 driver binaries. File compatibility does not establish that a particular system can load the driver or that playback is safe.

The patch changes the initial gain and the timing of selected converter commands. It cannot guarantee that sustained noise will stop. It does not fix analog output clicks, clicks when entering or leaving 192 kHz, or reported channel swaps.

## Release and file identity

`Xonar.ps1` verifies the input hashes and original bytes before applying fixed offsets. It appends code in a non-writable executable section and recalculates the PE checksum. For 1825 the copy excludes the old certificate table. The installed original stays intact. The assembly files document the timing routines. You do not need an assembler for `Check` or `Build`.

The installation record identifies the release and unsigned target hash. `Status` checks these fields, the signed copy and the signer. Recovery accepts specific older records only when their identity and driver checks pass. See [recovery](RECOVERY.md).

## Startup gain

The ASUS STX and UNi 1.80a packages share a driver binary. The ASUS STX II and UNi 1.80b packages also share a binary, although their INF versions differ. Every profile still requires its own matching INF and device checks.

| Driver family | Constructor RVA | Gain store file offset | Gain update RVA | Process RVA |
|---|---|---|---|---|
| ASUS STX / UNi 1.80a | 0x28A50 | 0x28087 | 0x1B7D60 | 0x299C0 |
| ASUS STX II / UNi 1.80b | 0x28AA0 | 0x280D7 | 0x1B7DF0 | 0x29A10 |
| UNi 1.81a | 0x10890 | 0xFEC7 | 0x1C1840 | 0x117C0 |

RVA means relative virtual address. The first 87 bytes of all three constructors match. The channel loop initializes the current gain at object offset `0xD4` to floating-point 1.0. The requested target is at `0x90`. The patch changes the current gain initializer from `C7 00 00 00 80 3F` to `C7 00 00 00 00 00`. Adjacent unity stores stay intact. Searching for this instruction alone gives ambiguous matches.

### What the mixer replay checks

[GainReplay.py](GainReplay.py) checks a setup path that sets a pending-update flag, creates a processor through a factory and calls the gain updater, rate setter and mode setter. Factory calls are at RVAs `0x1B99E7` (1823), `0x1B9A77` (11.5) and `0x1C3457` (1825). The replay verifies the setup calls and invokes the mixer functions with synthetic stereo data, simulated allocation and a stubbed external call. It also exercises a later volume update on an existing processor. Other stream paths and Windows scheduling remain unverified.

For each distinct driver the replay compares the stock mixer, the patched mixer and a stock control initialized at the requested target.

- **192 conditions** cover eight rate and frame-count combinations, two internal modes, two SIMD selections and six levels. Mode 0 settles at the requested gain on the tested path. Mode 1 can apply additional scaling. The internal modes have no established mapping to panel controls.
- **160 negative-level conditions** check that the stock first-block peak exceeds 0.98 and the requested target. The other 32 conditions test a fade at unity gain. This fade can soften the start of a sound.
- **288 asymmetric stereo cases** compare left and right behavior against independent equal-level controls.
- **32 ordering groups** check what happens when the gain update comes before or after processing. The constructor leaves the target untouched. When processing starts first, a zero-filled target gives a silent patched first block, while a unity-filled target lets both versions exceed 0.98. Updating first bounds the patched peak in this model.

For example, at 48 kHz, 128 frames and a requested −24.354431 dB, the stock first-block peak was 0.9926605 and the settled gain was 0.060546875. The patched peak and settled gain were both 0.060546875. These are ratios to a synthetic input. They cannot establish acoustic output or hearing safety.

### Numerical tolerances

The replay log gives minimum stock peak gain below unity and maximum absolute sample differences by rate, frame count, mode and SIMD selection. After a later update, scalar mode 1 differed by at most 2.981e-8 at both 48 and 192 kHz with 512 frames. Both cases were exact at 128 frames. The 441- and 480-frame cases had residuals up to 5.963e-6. Differences in block two stayed below 1e-5. Later blocks require exact equality except for combinations explicitly bounded in the replay. These are numerical regression checks. They do not explain a physical switching pulse.

## Sample-rate timing

With interrupts enabled and a suitable interrupt level, the replay requests the delay at **44.1, 48, 96 and 192 kHz**. It checks for unchanged timing at **32, 64, 88.2 and 176.4 kHz**.

The patch retains the `9C/16` command. At three selected format-change call sites it requests a relative, non-alertable 1 ms kernel delay. [Timing.asm](Timing.asm) covers 1823 and 11.5. [Timing1825.asm](Timing1825.asm) replaces an inline wait in 1825.

The routine checks that interrupts are enabled and the current interrupt request level permits a sleep under [Microsoft's delay contract](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/wdm/nf-wdm-kedelayexecutionthread). It accepts PASSIVE and APC levels. Other callers, disabled interrupts, a higher level or a failed delay retain the original wait.

A successful wait has no independent lower-bound check. A thread can wake early or late. Another thread can issue a command while the first sleeps. The patch has no controller-wide serialization. Lock ownership, actual wake times, physical bus traffic and the frequency of fallback remain unknown.

### What the timing replay checks

[TimingReplay.py](TimingReplay.py) verifies the three return sites, the call and the delay import. It runs the timing code against the stock implementation in Unicorn with simulated ports, kernel calls, time, interrupt flags and interrupt levels.

- In 11.5, `KeDelayExecutionThread` is at RVA `0x1DA020`. The return sites are `0x320760`, `0x320736` and `0x32071F`.
- In 1825, imports at `0x1E31B8`, `0x1E3318` and `0x1E3000` resolve to `KeDelayExecutionThread`, `PcGetTimeInterval` and `KeStallExecutionProcessor`. The writer restores RBX at `0x1B3572` without reading its prior value after the replaced wait.

Each profile runs eight rates under seven modeled conditions. Cases include high interrupt level, disabled interrupts, failed delay and early or late success. The replay checks register write order, delay calls and timing relative to the modeled wake. The early-success case returns after only 100 ticks (10 microseconds) of a 10,000-tick request. Five unrelated calls per profile include `9C/16` from an unlisted caller.

The model supplies each profile's subsystem ID to selected board setup code and checks two single-DAC states. For 1825 it executes subsystem selection, vtable setup and DAC creation before the format segment, with simulated port `0xA6` set to `0x30`. It skips intervening initialization and simulates allocation and hardware. The timing replay has no unsupported-subsystem control. The separate profile tests check rejection of mismatches.

## Guided setup coverage

[Launcher.Tests.ps1](Launcher.Tests.ps1) simulates device and service selection, the identical package pair, interrupted staging, incorrect hashes, decisions after a restart and damaged records. It simulates Test Mode consent, separate recovery, prior settings and loader mismatches. Driver actions, elevation and boot operations use stand-ins. These checks do not exercise a real boot configuration change. It cannot confirm installation of prerequisites, administrator prompts, driver loading or physical output. The launcher checks the hashes of the bundled engine and profile table.

[StartupTests.py](StartupTests.py) exercises both batch launchers with harmless scripts in a temporary folder. It covers an actual `RemoteSigned` rejection, approval and cancellation, changed files and a second launch. The stricter policy and managed-device cases use simulated values. These tests cannot verify publisher identity or predict every machine's application control rules.

## Reproduce the offline checks

[Pairs.ps1](Pairs.ps1) tests input mismatches, byte checks, overwrite refusal, simulated service switching and repeated rollback. [Lifecycle.ps1](Lifecycle.ps1) uses in-memory signing fixtures, damaged records and eight simulated file states per profile. The [contributor guide](RELEASE.md) lists the required inputs, commands and pass criteria. These checks require no live driver, device interaction, registry edits or boot changes.

---

This document is available under the [BSD 3-Clause License (BSD-3-Clause)](LICENSE.txt).

## Guided release checks

The restart tests simulate a process that never exits. They check both driver paths, the 90-second limit, original path selection and file retention. The damaged-record tests cover cancellation, invalid JSON, missing fields, an invalid hash, an unknown file and verified backup. These are simulations.

The lifecycle suite creates a disposable in-memory certificate, checks the encoded ten-year expiry, tests February 29 handling and verifies that older record dates remain unchanged. This does not test live Windows certificate creation, SignTool or driver loading.

The launcher tests check that only one session runs the guide after startup, including separate patch and restore routes, cancellation and read-only checks. They simulate changing the next boot setting during staging, a failure after service redirection, a removed service, independent changes to Test Mode, stale records and encryption status. The protected-copy simulation uses temporary folders and inert bytes. It tests changes to each file before and after verification. It does not exercise Windows permissions or real elevation. Lifecycle tests simulate interrupted preparation and matching earlier records.

## Device-only restart

The guided launcher uses [PnPUtil](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax) with one device instance and no force or reboot flag. [EnumDeviceDrivers](https://learn.microsoft.com/en-us/windows/win32/api/psapi/nf-psapi-enumdevicedrivers) requires SeDebugPrivilege on newer Windows versions. The path reader enables this privilege only on a temporary copy of the current token during inventory. It does not inspect other processes or persist privileges. Unavailable inventory, ambiguous paths, a nonzero restart result or failed verification require a Windows restart before relying on the change.

Verification compares the old and new loaded module paths, verifies on-disk hashes and checks the device and service. It cannot attest to in-memory bytes or the physical audio output. A recorded reload or boot time alone never authorizes cleanup. The engine checks the loaded path again before it removes files. If the original driver is already in use, restore can finish without a device restart. A failed device start during installation triggers an attempt to restore the original path. Windows problem code 14 indicates a pending restart. Offline tests simulate PnP and loaded paths.
