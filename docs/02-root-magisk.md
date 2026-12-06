# 2. Root with Magisk (without touching the kernel or TWRP)

**Why Magisk and not KernelSU?** KernelSU on a 4.14 non-GKI kernel only comes built into the kernel. Getting a newer one means building your own kernel, and our two attempts at that bootlooped (see [doc 5](05-kernel-experiments.md)). The official "Mint KSU" zip works, but it carries an April 2025 KernelSU snapshot (about v1.0.x). Magisk patches only the boot ramdisk, so the kernel stays the one Fresh shipped, and Magisk is current (v31.1 at the time of writing).

**Why boot and not recovery?** Stock Samsung phones that launched with Android 9 need Magisk in the *recovery* partition, which would replace TWRP. The Mint kernel builds with `CONFIG_ANDROID_SAR_RAMDISK=y`, and Fresh's boot image has a real ramdisk with `/init`, so boot patching works and TWRP stays.

## Steps

You need the stock Fresh boot image. Dump it from TWRP (see [doc 1](01-rom-and-recovery.md#back-up-first)); the Fresh zip also contains it as `boot.img`. Keep an unmodified copy: it is your way back.

### 1. Install the app and stage Magisk's own tools

You can patch from the Magisk app (Install → Select and patch a file), but we did it over adb so the flags are visible:

```bash
adb install Magisk-v31.1.apk
mkdir x && cd x && unzip -q ../Magisk-v31.1.apk 'lib/arm64-v8a/*' 'assets/*'
adb shell 'mkdir -p /data/local/tmp/mg'
for f in magiskboot magisk magiskinit init-ld magiskpolicy busybox; do
  adb push lib/arm64-v8a/lib$f.so /data/local/tmp/mg/$f
done
adb push assets/boot_patch.sh assets/util_functions.sh /data/local/tmp/mg/
adb push boot.img /data/local/tmp/mg/boot.img
adb shell 'chmod 755 /data/local/tmp/mg/*'
```

### 2. Use the same flags the app would

Magisk's `get_flags` computes them on the device:

```bash
adb shell 'cd /data/local/tmp/mg && ASH_STANDALONE=1 ./busybox sh -c ". ./util_functions.sh; get_flags; echo KEEPVERITY=\$KEEPVERITY KEEPFORCEENCRYPT=\$KEEPFORCEENCRYPT PATCHVBMETAFLAG=\$PATCHVBMETAFLAG"'
```

On our phone that printed `KEEPVERITY=true KEEPFORCEENCRYPT=false PATCHVBMETAFLAG=false`. The data partition is not encrypted after Fresh's format (`ro.crypto.state=unsupported`). Use whatever your phone reports.

### 3. Patch

```bash
adb shell 'cd /data/local/tmp/mg && KEEPVERITY=true KEEPFORCEENCRYPT=false PATCHVBMETAFLAG=false RECOVERYMODE=false ./busybox sh ./boot_patch.sh /data/local/tmp/mg/boot.img'
adb pull /data/local/tmp/mg/new-boot.img boot-magisk.img      # keep a copy on your computer
```

### 4. Flash it from TWRP

```bash
adb push boot-magisk.img /sdcard/magisk-boot.img
adb reboot recovery
adb shell 'dd if=/sdcard/magisk-boot.img of=/dev/block/platform/13520000.ufs/by-name/boot bs=1048576 && sync'
adb shell 'sha256sum /dev/block/platform/13520000.ufs/by-name/boot'   # must match your file's hash
adb reboot
```

### 5. Grant adb root

Open the Magisk app once; if it asks for "additional setup", let it. Then run:

```bash
adb shell /debug_ramdisk/su -c id
```

The first request shows a Superuser prompt on the phone. **If you miss it, Magisk saves "Shell" as denied**, and every later `su` fails at once with `Permission denied`. To fix that, open Magisk → Superuser and switch Shell on.

`magisk` and `su` live in `/debug_ramdisk` and aren't on adb's default `PATH`. Inside `adb shell su -c '...'` they work normally.

## Result on our phone

```
uid=0(root) gid=0(root) groups=0(root) context=u:r:magisk:s0
SELinux: Enforcing
```

SELinux stays Enforcing. Across several reboots afterwards, `logcat -b crash` showed no app crashes.

## Going back

Flash your unmodified `boot.img` the same way. If the phone won't boot at all, use [Download Mode + Heimdall](06-unbrick-download-mode.md).

Next: [Debian chroot](03-debian-chroot.md).
