#!/system/bin/sh
# Mounts everything the Debian chroot needs. Idempotent; runs in the global mount namespace
# (nsenter -t 1) so the mounts are visible to every app/shell, not just the caller.
[ "$NSENTERED" = 1 ] || NSENTERED=1 exec /data/adb/magisk/busybox nsenter -t 1 -m -- /system/bin/sh "$0" "$@"
R=/data/local/debian/rootfs
BB=/data/adb/magisk/busybox
# not "mountpoint": a bind of a dir onto itself has the same st_dev, so it never looks mounted and gets stacked
is_mnt() { $BB awk -v m="$1" '$5 == m { f = 1 } END { exit !f }' /proc/self/mountinfo; }

# /data is nosuid,nodev: rebind the rootfs so sudo (suid) and /dev nodes work inside
if ! is_mnt $R; then
  $BB mount --bind $R $R && $BB mount -o remount,bind,suid,dev,exec $R
fi
is_mnt $R/proc    || $BB mount -t proc proc $R/proc
is_mnt $R/sys     || $BB mount -t sysfs sysfs $R/sys
is_mnt $R/dev     || $BB mount --bind /dev $R/dev
is_mnt $R/dev/pts || $BB mount -t devpts -o gid=5,mode=620,ptmxmode=666 devpts $R/dev/pts
mkdir -p $R/dev/shm
is_mnt $R/dev/shm || $BB mount -t tmpfs -o mode=1777 tmpfs $R/dev/shm
mkdir -p $R/sdcard
is_mnt $R/sdcard  || $BB mount --bind /storage/emulated/0 $R/sdcard
# Android has no resolv.conf for us to copy. single-request: some networks lose one of two
# lookups sent together (IPv4 and IPv6), and every new connection then waits 5 s.
printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\noptions single-request\n' > $R/etc/resolv.conf
exit 0
