#!/system/bin/sh
# Starts what is linked in Debian's /etc/service, with runit (apt install runit): the chroot has no init.
D=/data/local/debian
BB=/data/adb/magisk/busybox
[ -x $D/rootfs/usr/bin/runsvdir ] || exit 0
/system/bin/sh $D/bin/mount.sh || exit 1
$BB chroot $D/rootfs /usr/bin/pgrep -x runsvdir >/dev/null && exit 0
$BB setsid $BB chroot $D/rootfs /usr/bin/env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  LANG=C.UTF-8 /usr/bin/runsvdir -P /etc/service </dev/null >/dev/null 2>&1 &
