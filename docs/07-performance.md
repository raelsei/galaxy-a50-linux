# 7. Performance tuning

Set your expectations first. Fresh is already lean: right after boot our phone had about 2.6 GB of RAM available out of 5.4 GB usable. Disabling extras saves a couple of hundred MB. **What makes the UI *feel* faster is shorter animations.**

## Animations at 0.5x

```bash
for k in window_animation_scale transition_animation_scale animator_duration_scale; do
  adb shell settings put global $k 0.5
done
```

## Fresh performance mode

Fresh has its own setting under the Zest settings screen (opened with `adb shell am start -n cf.tenseventyseven.fresh/.zest.SettingsActivity`), **Performance mode**:

| Mode | `settings system fresh_system_performance_mode` |
|---|---|
| Gaming | (not checked) |
| Balanced (default) | 0 |
| **Multitasking** | 1 |

We use **Multitasking**: Fresh says it keeps more apps alive in the background, which suits Termux. It's a radio button in that screen; we only read the values back from `settings`.

## Disabled packages

[`scripts/tune/disable-list.txt`](../scripts/tune/disable-list.txt) lists them. They are disabled with `pm disable-user --user 0`, not uninstalled; [`revert.sh`](../scripts/tune/revert.sh) turns them back on. We picked apps that were actually **running in the background** in `dumpsys meminfo` and that nothing essential depends on:

| Package | What it is | RAM when running |
|---|---|---|
| `com.samsung.android.app.routines` | Modes & Routines | 33 MB |
| `com.samsung.android.smartsuggestions` | Smart suggestions | 29 MB |
| `com.sec.android.app.samsungapps` | Galaxy Store (Fresh is EOL; Samsung apps won't update anyway) | 29 MB |
| `com.samsung.android.inputshare` | Multi Control | 14 MB |
| `com.samsung.android.forest` | Digital Wellbeing | 11 MB |
| `com.samsung.android.app.interpreter` | Interpreter | 10 MB |
| `com.samsung.android.mdx` (+`.kit`, `.quickboard`) | Link to Windows | 9 MB |
| `rubin.app`, `dqagent`, `da.daagent` | usage profiling, telemetry, Dual Messenger agent | — |
| `DataCreate`, `com.sec.automation` | factory/test tools | — |
| `service.stplatform`, `beaconmanager`, `watchmanagerstub`, `easyMover.Agent` | SmartThings, beacons, Wearable, Smart Switch agents | — |
| `gearhead`, `hiya.star`, `aiwallpapers` | Android Auto, caller ID, AI wallpapers | — |

**Deliberately kept:** anything for calls/SMS/IMS, the keyboard, camera, screenshots (`smartcapture`), Quick Share, Find My Mobile, Google Play services, Android System Intelligence, `sm_cn` (despite the name it belongs to Device Care; we didn't try disabling it), Samsung Core Services (`scs`), DeX components.

After disabling everything and rebooting, `logcat -b crash` was empty, and Wi-Fi, Bluetooth and SSH all worked.

```bash
grep -oE '^[a-z][a-zA-Z0-9_.]+' scripts/tune/disable-list.txt | while read -r p; do
  adb shell -n pm disable-user --user 0 "$p"      # -n: without it adb eats the loop's stdin and stops after one package
done
```

## Battery protection

**Settings → Battery → Battery protection → Maximum.** This is mainly for battery health; see [doc 4](04-power-and-charging.md).

## What we did *not* touch

- The CPU governor (`energy_adaptive`, Samsung's default) and Mint's own tuning.
- Background process limits: lowering them breaks notifications.
- Debian itself: when idle only `sshd` runs (a few MB of RAM), and on battery everything in Debian is paused.
