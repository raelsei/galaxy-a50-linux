#!/system/bin/sh
# Opens a Debian shell. Usage: enter.sh            -> login as "user"
#                              enter.sh root       -> root shell
#                              enter.sh -c 'cmd'   -> run a command as user
D=/data/local/debian
/system/bin/sh $D/bin/mount.sh || exit 1
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin TERM=${TERM:-xterm-256color}
unset LD_PRELOAD TMPDIR PREFIX
case "$1" in
  root) exec /data/adb/magisk/busybox chroot $D/rootfs /bin/bash -l ;;
  -c)   shift; exec /data/adb/magisk/busybox chroot $D/rootfs /bin/su - user -c "$*" ;;
  *)    exec /data/adb/magisk/busybox chroot $D/rootfs /bin/su - user ;;
esac
