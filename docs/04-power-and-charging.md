# 4. Power and charging

The goal: on a charger, the phone acts as a small always-on Linux box without wearing out its battery. On battery, Debian shouldn't cost anything.

`scripts/phone/service.d/debian.sh` (a Magisk `service.d` script) does all of it:

| State | What happens |
|---|---|
| **Charger connected** | Debian processes resume (`SIGCONT`), `sshd` starts, and a wakelock keeps the CPU awake with the screen off. |
| **On battery** | Debian processes are paused (`SIGSTOP`) and the wakelock is released, so the phone deep-sleeps as usual. Paused jobs continue where they were when you plug back in. |
| **Termux shells** | Not paused. An interactive `debian` shell keeps working on battery. (Rule: processes that have a tty and are not under `sshd` are left alone.) |

Every transition is logged to `/data/local/debian/power.log`:

```
2026-12-06 17:25:12 charger=off
2026-12-06 17:26:21 charger=on
```

In our unplug/replug test, SSH went down 6 s after unplugging and was back 1 s after the service saw the charger.

## Run from the adapter, not the battery ("bypass charging")

Turn on **Settings → Battery → Battery protection → Maximum**. Charging then stops at 80%.

What we measured while plugged in with protection holding:

```
$ cat /sys/class/power_supply/battery/{status,current_now}
Not charging
0                 # mA: nothing flows in or out of the battery
$ dumpsys battery | grep powered
  AC powered: true
```

The phone runs entirely on the adapter and the battery just sits there. Expensive phones sell this as "bypass charging"; on the A50 you get it from Samsung's battery protection. CPU speed is the same either way. The only differences: the battery isn't cycling, and the phone stays cooler.

Note: if the phone is above 80% when you plug in, it stays at that level. With 0 mA it doesn't drain down to 80%.

## Trap 1: Mint drops wakelocks after 750 ms

The classic way to keep a rooted phone awake is `echo mylock > /sys/power/wake_lock`. On this kernel it **silently disappears after 0.75 s**:

```
CONFIG_PM_WAKELOCKS=y
CONFIG_WAKELOCKS_DEFAULT_TIMEOUT=y
CONFIG_WAKELOCKS_TIMEOUT=750
```

Mint gives every wakelock written *without* a timeout a 750 ms default. That's good for battery and bad for us. An explicit timeout is honored, so the service writes a 60 s lock and renews it every 20 s:

```sh
echo "debian 60000000000" > /sys/power/wake_lock   # name + timeout in ns
```

## Trap 2: plugging into a Mac can make the *phone* the power source

After replugging into a MacBook's USB-C port, adb worked but the battery was **discharging**:

```
$ cat /sys/class/power_supply/battery/online
21                                    # SEC_BATTERY_CABLE_OTG
$ cat /sys/class/typec/port0/power_role
[source] sink                         # the phone was powering the Mac
```

Samsung's battery driver puts the cable type in `battery/online` (enum `sec_battery_cable` in `drivers/battery_v2/include/sec_charging_common.h`): 1 = none, 3 = TA, 4 = USB, 19 = PDIC, 21 = OTG… The fix is a USB-C role swap:

```sh
echo sink > /sys/class/typec/port0/power_role
# battery/online -> 19 (PDIC), "AC powered: true"
```

The service does this once per connection when a partner is attached and the phone is `[source]`. Against a real OTG device, such as a USB stick that can't supply power, the swap is simply refused, so nothing breaks. We've watched the manual swap work; the automatic one hasn't been needed yet in our tests.

## Trap 3: detecting the charger while asleep

On battery, the CPU is suspended most of the time and `sleep`'s clock doesn't run while it is. Plugging in wakes the phone only for a few seconds. With a 20 s poll the service could miss that window, so it polls every 2 s while on battery. That costs nothing while asleep and almost nothing while awake. The first thing it does on detecting a charger is take the wakelock, so the phone can't fall asleep halfway through resuming.

"Plugged in" means `/sys/class/power_supply/{ac,usb,wireless}/online` = 1. That stays true while battery protection holds at 80% (status `Not charging`).

## Checking it

```bash
adb shell su -c 'tail /data/local/debian/power.log; cat /sys/power/wake_lock; cat /sys/class/power_supply/battery/current_now'
```

Next: [kernel experiments](05-kernel-experiments.md).
