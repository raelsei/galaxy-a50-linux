#!/usr/bin/env bash
# Builds a Debian 13 (trixie) arm64 rootfs tarball for an Android root chroot.
# Needs scripts/authorized_keys (your SSH public key). Run from the scripts/ folder:
#   docker run --rm --privileged --platform linux/arm64 -v "$PWD":/work debian:trixie bash /work/build-rootfs.sh
# (on an x86 host Docker emulates arm64 via QEMU: works, just slower)
set -euo pipefail
[ -s /work/authorized_keys ] || { echo "put your SSH public key in scripts/authorized_keys first"; exit 1; }
apt-get update -qq && apt-get install -y -qq debootstrap >/dev/null
R=/rootfs
debootstrap --variant=minbase \
  --include=openssh-server,sudo,locales,ca-certificates,nano,less,curl,wget,iproute2,iputils-ping,procps,bash-completion,tzdata,git,htop \
  trixie "$R" http://deb.debian.org/debian

cat > "$R/etc/apt/sources.list.d/debian.sources" <<'EOF'
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware

Types: deb
URIs: http://security.debian.org/debian-security
Suites: trixie-security
Components: main contrib non-free non-free-firmware
EOF
rm -f "$R/etc/apt/sources.list"
echo a50 > "$R/etc/hostname"
printf '127.0.0.1 localhost\n127.0.1.1 a50\n::1 localhost\n' > "$R/etc/hosts"
sed -i 's/^# *\(en_US.UTF-8\)/\1/; s/^# *\(tr_TR.UTF-8\)/\1/' "$R/etc/locale.gen"
chroot "$R" locale-gen >/dev/null
echo 'LANG=en_US.UTF-8' > "$R/etc/default/locale"
ln -sf /usr/share/zoneinfo/Europe/Istanbul "$R/etc/localtime"; echo Europe/Istanbul > "$R/etc/timezone"

# Android only lets members of these groups use the network (paranoid network)
chroot "$R" groupadd -g 3003 aid_inet
chroot "$R" groupadd -g 3004 aid_net_raw
chroot "$R" groupadd -g 3005 aid_net_admin
chroot "$R" usermod -aG aid_inet,aid_net_raw _apt
chroot "$R" usermod -g aid_inet _apt   # apt downloads as _apt; needs inet as primary/effective group
chroot "$R" useradd -m -s /bin/bash -G sudo,aid_inet,aid_net_raw user
chroot "$R" usermod -p '*' user   # no password; not "!" (sshd without PAM refuses locked accounts)
echo 'user ALL=(ALL) NOPASSWD:ALL' > "$R/etc/sudoers.d/user"; chmod 440 "$R/etc/sudoers.d/user"

mkdir -p "$R/home/user/.ssh"
cp /work/authorized_keys "$R/home/user/.ssh/authorized_keys"
chroot "$R" chown -R user:user /home/user/.ssh
chmod 700 "$R/home/user/.ssh"; chmod 600 "$R/home/user/.ssh/authorized_keys"
cat > "$R/etc/ssh/sshd_config.d/a50.conf" <<'EOF'
Port 2222
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
UsePAM no
# UsePAM is off, so /etc/default/locale is never read: set it here
SetEnv LANG=en_US.UTF-8
EOF
rm -f "$R"/etc/ssh/ssh_host_*   # generated on the phone at first start, so the image carries no host keys
apt-get -qq clean; rm -rf "$R/var/cache/apt/archives/"*.deb "$R/var/lib/apt/lists/"*
tar --numeric-owner -C "$R" -czf /work/debian13-arm64.tar.gz .   # gzip: the phone's busybox tar can't do zstd
ls -l /work/debian13-arm64.tar.gz
