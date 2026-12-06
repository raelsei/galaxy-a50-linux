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

There are three lists in [`scripts/tune/`](../scripts/tune/). Everything is disabled with `pm disable-user --user 0`, not uninstalled, and [`revert.sh`](../scripts/tune/revert.sh) turns a list back on:

```bash
./revert.sh                          # disable-list.txt (also resets animations to 1x)
./revert.sh disable-google.txt
./revert.sh disable-samsung-ai.txt
```

To apply a list:

```bash
grep -oE '^[a-z][a-zA-Z0-9_.]+' scripts/tune/disable-google.txt | while read -r p; do
  adb shell -n pm disable-user --user 0 "$p"      # -n: without it adb eats the loop's stdin and stops after one package
done
```

### 1. Samsung extras: [`disable-list.txt`](../scripts/tune/disable-list.txt)

We picked apps that were actually **running in the background** in `dumpsys meminfo` and that nothing essential depends on:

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

### 2. Google extras: [`disable-google.txt`](../scripts/tune/disable-google.txt)

We measured before cutting anything (`dumpsys netstats detail` per UID and `dumpsys alarm` wakeups, about 1.5 h after boot). Google Play services turned out to be quiet: **0.7 MB** of traffic and 2 wakeups. The real waste was **Google TTS, which downloaded 46 MB of voice data in the background**. Samsung's own TTS stays and takes over.

| Disabled | Why |
|---|---|
| `com.google.android.tts` | the 46 MB background downloads |
| `com.google.android.as`, `.as.oss` | Android System Intelligence + Private Compute Services (35 MB RAM); you lose Live Caption, smart text selection and app predictions |
| `com.google.android.safetycore` | on-device content classification for Google Messages |
| `gms.location.history` | Location History / Timeline |
| `federatedcompute` | federated learning |
| `feedback`, `partnersetup`, `onetimeinitializer`, `apps.restore`, `contactkeys` | setup-time or feedback agents, key verifier |
| `ar.core`, `voiceaccess`, `scribe` (Live Transcribe), `printservice.recommendation`, `carrierwifi` | features we don't use |

**Kept:** `gms`, `gsf`, Play Store, WebView, adaptive battery (`turbo`), permission controller, media/contacts providers, setup wizard, sync adapters, emergency alerts (`cellbroadcast*`), `configupdater`, `networkstack`.

### 3. Samsung AI / Bixby: [`disable-samsung-ai.txt`](../scripts/tune/disable-samsung-ai.txt)

Bixby Vision (+ framework), "Hi Bixby" voice wake-up, AI call assistant, Gallery Remaster and Stories, visual AI cloud core, AR Doodle, Smart Stay (it watches your face with the front camera), Live Focus viewer, sticker center, wallpaper dress room, Edge People stripe, and S Pen Air command (the A50 has no S Pen).

**Kept, because camera, gallery or keyboard depend on them:** Samsung Core Services (`scs`), `cmh`, `mediasearch`, `sume.nn.service`, `singletake.service`, `sdk.ocr`, `sdk.handwriting`, `aware.service` (Quick Share), `smartcapture` (screenshots).

### Also kept across all lists

Anything for calls/SMS/IMS, the keyboard, camera, Quick Share, Find My Mobile, `sm_cn` (despite the name it belongs to Device Care; we didn't try disabling it) and DeX components.

### Tested after disabling all 52

After a reboot we launched Camera, Gallery, Phone, Messages, Settings, My Files, Play Store and Chrome; all started. The keyboard was running, and Wi-Fi, Bluetooth and the Debian SSH worked. `logcat -b crash` and the `am_anr`/`am_crash` events were empty. A 180-swipe TikTok stress test before the Google/AI lists also showed no crashes. With 9 apps cached, 2.2 GB of RAM was still available.

## Privacy toggles

- **Google usage & diagnostics:** off. It was already off on our phone. The screen isn't exported to adb, so open it as root:
  `adb shell su -c 'am start -n com.google.android.gms/.usagereporting.settings.UsageReportingActivity'`
- **Ads personalization:** opted out, via `su -c 'am start -n com.google.android.gms/.adid.settings.AdsSettingsActivity'` → "Opt out of Ads Personalization". This GMS version offers "Reset advertising ID" rather than "Delete".

## Battery protection

**Settings → Battery → Battery protection → Maximum.** This is mainly for battery health; see [doc 4](04-power-and-charging.md).

## What we did *not* touch

- The CPU governor (`energy_adaptive`, Samsung's default) and Mint's own tuning.
- Background process limits: lowering them breaks notifications.
- Debian itself: when idle only `sshd` runs (a few MB of RAM), and on battery everything in Debian is paused.
