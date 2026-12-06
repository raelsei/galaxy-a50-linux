# 6. Unbrick: Download Mode + Heimdall (from a Mac)

Both of our custom kernels looped or hung at the Samsung logo, and we couldn't get into TWRP from the loop. This is how we restored the boot partition both times. It takes about 5 minutes once you have the button sequence right.

**You need a backup of a known-good `boot` partition.** Take one before flashing anything (see [doc 1](01-rom-and-recovery.md#back-up-first)). The Fresh zip's `boot.img` also works for a stock Fresh setup.

## Heimdall on macOS

Odin is Windows-only, and the Homebrew `heimdall-suite` cask is disabled. Build the maintained fork:

```bash
brew install libusb cmake pkgconf
git clone https://git.sr.ht/~grimler/Heimdall && cd Heimdall
cmake -S . -B build -DDISABLE_FRONTEND=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build -j8
build/bin/heimdall version     # v2.2.2
```

Without `pkgconf`, CMake can't find libusb.

## Getting into Download Mode from a bootloop

The usual "power off, then hold Vol Up + Vol Down and plug in" doesn't work when the phone never stays off. What worked for us:

1. **Unplug** the USB cable.
2. Hold **Vol Up + Vol Down** together and keep holding, even while the Samsung logo comes and goes.
3. While still holding, **plug the cable into the computer**. If nothing happens, unplug and plug again, still holding. Plugging in just as it restarts works best. **The plug-in is what triggers Download Mode.**
4. A blue/cyan "Warning" screen appears. Release, then press **Vol Up** once to continue.

If the phone is frozen on the logo instead of looping: first hold **Vol Down + Power** for about 10 s to force a restart. As soon as the screen goes black, release Power and add Vol Up, so you're holding Vol Up + Vol Down, and plug in.

On macOS, the phone in Download Mode shows up as **"Gadget Serial"** by **SAMSUNG**:

```bash
ioreg -p IOUSB -l -w0 | grep '"USB Product Name"'
```

## Flash the boot backup

The connection can drop between `detect` and `flash`. That happened to us once ("Failed to detect compatible download-mode device"), so retry in a loop:

```bash
H=path/to/heimdall; B=boot-good.img
for i in $(seq 1 300); do
  if $H detect >/dev/null 2>&1; then
    sleep 3
    $H flash --BOOT "$B" --no-reboot && break
  fi
  sleep 2
done
```

- The partition is named `BOOT` in the A50's PIT. If a name is wrong, Heimdall fails before writing anything.
- `--no-reboot` leaves the phone in Download Mode. That gives you a chance to go straight into **TWRP** next (Vol Down + Power, then switch to Vol Up + Power the moment the screen goes black) and grab the crash log from `/sys/fs/pstore` before Android overwrites it. Without `--no-reboot`, the phone boots straight into Android.
- To leave Download Mode, hold Vol Down + Power.

Both times, the phone booted normally with all data intact: only `boot` was written.

## Not tested

- Restoring other partitions this way. Heimdall supports it, but we only ever needed `BOOT`.
- Flashing a TWRP `.img.tar` with Heimdall (`--RECOVERY recovery.img`). It should work the same way.
