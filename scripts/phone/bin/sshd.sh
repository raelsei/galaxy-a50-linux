#!/system/bin/sh
# Starts the Debian SSH server on port 2222 (key-only login, user "user").
D=/data/local/debian
/system/bin/sh $D/bin/mount.sh || exit 1
C="/data/adb/magisk/busybox chroot $D/rootfs"
$C /usr/bin/ssh-keygen -A >/dev/null 2>&1   # creates host keys on first run only
mkdir -p $D/rootfs/run/sshd
$C /usr/bin/pgrep -x sshd >/dev/null || $C /usr/sbin/sshd
