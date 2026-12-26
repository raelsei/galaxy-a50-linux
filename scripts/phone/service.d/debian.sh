#!/system/bin/sh
# Magisk boot service: Debian follows the charger.
#  plugged in  -> resume Debian processes, start SSH and the runit services, hold a wakelock so it stays reachable with the screen off
#  on battery  -> stop SSH, pause (SIGSTOP) everything running in Debian, release the wakelock
# Paused processes are not lost; they continue when the charger is plugged back in.
D=/data/local/debian
R=$D/rootfs
LOG=$D/power.log
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 2; done
sleep 5

plugged() {  # any charger online (also true when battery protection holds at 80% and status is "Not charging")
  for s in ac usb wireless; do [ "$(cat /sys/class/power_supply/$s/online 2>/dev/null)" = 1 ] && return 0; done
  return 1
}
under_sshd() {  # is $1 sshd or a descendant of it?
  p=$1
  while [ "$p" -gt 1 ] 2>/dev/null; do
    [ "$(cat /proc/$p/comm 2>/dev/null)" = sshd ] && return 0
    p=$(cut -d' ' -f4 /proc/$p/stat 2>/dev/null) || return 1
  done
  return 1
}
debian_pids() {  # Debian processes, except interactive Termux shells (have a tty, not under sshd)
  for d in /proc/[0-9]*; do
    [ "$(readlink $d/root 2>/dev/null)" = "$R" ] || continue
    p=${d#/proc/}
    tty=$(cut -d' ' -f7 $d/stat 2>/dev/null)
    if [ "$tty" != 0 ] && ! under_sshd $p; then continue; fi
    echo $p
  done
}

fix_power_role() {  # a USB-C host like a Mac can end up as sink, so the phone powers the Mac and drains
  T=/sys/class/typec/port0
  if [ -e /sys/class/typec/port0-partner ]; then
    if [ -z "$swapped" ] && grep -q '\[source\]' $T/power_role 2>/dev/null; then
      echo sink > $T/power_role 2>/dev/null && echo "$(date '+%F %T') power_role -> sink" >> $LOG
      swapped=1   # once per connection; a real OTG device (USB stick) just refuses the swap
    fi
  else
    swapped=""
  fi
}

state=""
while true; do
  fix_power_role
  if plugged; then new=on; else new=off; fi
  if [ "$new" != "$state" ]; then
    if [ $new = on ]; then
      echo "debian 60000000000" > /sys/power/wake_lock   # first, so the phone can't fall asleep mid-resume
      for p in $(debian_pids); do kill -CONT $p 2>/dev/null; done
      /system/bin/sh $D/bin/sshd.sh
      /system/bin/sh $D/bin/services.sh
    else
      for p in $(debian_pids); do kill -STOP $p 2>/dev/null; done
      echo debian > /sys/power/wake_unlock
    fi
    echo "$(date '+%F %T') charger=$new" >> $LOG
    state=$new
  fi
  # Mint drops wakelocks without a timeout after 750 ms, so hold a 60 s one and renew it every loop
  # On battery the CPU deep-sleeps and sleep's clock stops, so poll every 2 s: plugging in only
  # wakes the phone for a few seconds and the loop must notice within that window.
  if [ $state = on ]; then echo "debian 60000000000" > /sys/power/wake_lock; sleep 20; else sleep 2; fi
done
