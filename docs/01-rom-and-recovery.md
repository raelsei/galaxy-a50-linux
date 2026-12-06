# 1. ROM and recovery: Fresh 6.5.3 + TWRP 3.7.1

Fresh is a One UI 6.1.1 (Android 14) port for the A50. It runs on top of the Android 11 vendor and ships its own kernel, Mint. It is the most up-to-date One UI you can get on this phone. The device is end-of-life, and Fresh 6.5.3 (Aug 2025) is the last release.

- ROM: [XDA thread](https://xdaforums.com/t/rom-oneui-6-1-1-a50-fresh-simply-awesome.4752975/), [SourceForge downloads](https://sourceforge.net/projects/freshroms/files/Releases/6.5.3/a50/)
- TWRP for the A50: [XDA thread](https://xdaforums.com/t/recovery-official-twrp-3-7-1-0-for-the-galaxy-a50.4735158/)

## Before you start

- **Unlock the bootloader** (Developer options → OEM unlocking, then the long-press-volume-up screen in Download Mode). This wipes the phone and trips Knox.
- After unlocking, our phone reported `vbmeta flags = 3` (verification disabled) and `verifiedbootstate = orange`. With that, the bootloader accepts unsigned boot and recovery images.

## Back up first

Do this from TWRP, before formatting anything. The partitions worth keeping are `efs`, `sec_efs`, `cpefs` (IMEI and modem calibration; **losing these kills mobile data and calls**), plus `boot`, `recovery`, `dtb`, `dtbo`, `vbmeta`, `param`, `up_param`, `persistent`, `steady`, `omr`, `keydata` and `keystorage`.

```bash
# From your computer while the phone is in TWRP (adb works there):
for p in efs sec_efs cpefs boot recovery dtb dtbo vbmeta param up_param persistent steady omr keydata keystorage; do
  adb exec-out "dd if=/dev/block/by-name/$p bs=1048576 2>/dev/null" > $p.img
done
shasum -a 256 *.img > SHA256SUMS
```

> **Busybox `dd` gotcha.** TWRP's busybox rejects `bs=4M` with "illegal number" and copies **nothing**. Always give `bs` as a plain number: `bs=1048576`. Check that the files aren't 0 bytes. One of ours was, after exactly this mistake.

Check that `efs.img` isn't empty or all zeros before you continue.

## Install TWRP 3.7.1_12-0

Getting a working TWRP was the hardest part for us: several builds either failed to boot or couldn't decrypt. 3.7.1_12-0 works with Fresh 6.5.3, and the Fresh zip itself contains a `recovery.img` that is **byte-identical** to it. We compared SHA-256 hashes.

From an existing working recovery:

```bash
adb push recovery.img /tmp/recovery.img
adb shell dd if=/tmp/recovery.img of=/dev/block/by-name/recovery bs=1048576
adb reboot recovery
```

If you have no working recovery, flash the `.img.tar` from Download Mode with Odin or Heimdall (see [doc 6](06-unbrick-download-mode.md)).

Test the new TWRP on its own first: reboot into it and check that adb works. Only then format anything.

### TWRP shows a black screen

On our phone, TWRP sometimes booted with the screen off: backlight at 0 and the framebuffer blanked. The buttons did nothing, but adb worked. Fix it over adb:

```bash
adb shell 'echo 0 > /sys/class/graphics/fb0/blank; echo 200 > /sys/class/backlight/panel/brightness'
```

The same thing happened again during Fresh's first-boot setup wizard, and the same fix worked there.

### TWRP isn't visible to adb

The phone was in TWRP, but `adb devices` was empty and macOS didn't see any USB device. **Unplugging and replugging the cable** fixed it every time. Going to Advanced → ADB Sideload and cancelling also restarts TWRP's adb.

## Install Fresh

Fresh needs a clean `/data`. From TWRP, with the zip on the phone:

```bash
adb shell twrp format data
adb reboot recovery            # important, see below
adb push FRSH-UP1A_a50_6.5.3.03R_25080301_OFFICIAL-signed.zip /sdcard/fresh.zip
adb shell twrp install /sdcard/fresh.zip
adb reboot
```

> **`twrp wipe cache` hung after `format data`** until we rebooted into recovery again. Reboot recovery after formatting before doing anything else.

The first boot takes a few minutes. Fresh's setup wizard then says it needs a restart after setup; let it.

## After first boot

- Enable USB debugging again.
- Turn off Android's "phantom process killer", which kills Termux's background processes after a while. From a computer:
  ```bash
  adb shell settings put global settings_enable_monitor_phantom_procs false
  ```

Next: [root with Magisk](02-root-magisk.md).
