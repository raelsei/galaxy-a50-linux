#!/system/bin/sh
# Runs ON THE PHONE as root (install.sh calls it). Files are staged in /data/local/tmp/a50-linux.
# Safe to re-run: an existing Debian rootfs is kept, scripts and the boot service are refreshed.
set -e
S=/data/local/tmp/a50-linux
D=/data/local/debian
BB=/data/adb/magisk/busybox
[ -x $BB ] || { echo "error: $BB not found - is Magisk installed and set up?"; exit 1; }

mkdir -p $D/bin $D/rootfs
if [ -e $D/rootfs/bin/bash ]; then
  echo "- Debian rootfs already present, keeping it"
elif [ -f $S/debian.tar.gz ]; then
  echo "- extracting Debian rootfs (takes a minute)"
  (cd $D/rootfs && $BB tar -xzpf $S/debian.tar.gz --numeric-owner)
else
  echo "error: no rootfs on the phone and no tarball given (pass debian13-arm64.tar.gz to install.sh)"; exit 1
fi

echo "- installing scripts"
cp $S/bin/*.sh $D/bin/ && chmod 755 $D/bin/*.sh
mkdir -p /data/adb/service.d
cp $S/service.d/debian.sh /data/adb/service.d/debian.sh && chmod 755 /data/adb/service.d/debian.sh

T=/data/data/com.termux/files/usr/bin
if [ -d $T ]; then
  echo "- adding the 'debian' command to Termux"
  U=$(stat -c %u $T)
  cp $S/termux-debian $T/debian && chown $U:$U $T/debian && chmod 700 $T/debian
  chcon "$(ls -Z $T/bash | cut -d' ' -f1)" $T/debian || true   # same SELinux label as Termux's own files
else
  echo "- Termux not installed (or never opened): skipping the 'debian' command"
fi

echo "- (re)starting the boot service"
for d in /proc/[0-9]*; do
  case "$(cat $d/cmdline 2>/dev/null | tr '\0' ' ')" in  # Magisk starts it at boot as ".../busybox sh <script>"
    "sh /data/adb/service.d/debian.sh "|*"/busybox sh /data/adb/service.d/debian.sh ") kill -9 ${d#/proc/} ;;
  esac
done
$BB setsid sh /data/adb/service.d/debian.sh </dev/null >/dev/null 2>&1 &
sleep 1
rm -rf $S
echo "- done. SSH comes up on port 2222 within ~10 s while the phone is on a charger."
