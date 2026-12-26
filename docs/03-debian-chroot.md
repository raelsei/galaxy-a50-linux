# 3. Debian 13 chroot

A plain chroot. Debian's binaries run directly on Android's kernel at native speed, with no proot and no VM. Root comes from Magisk.

## Why a chroot (and not Termux proot-distro, or Droidspaces)

| Option | Speed | systemd / Docker | Needs |
|---|---|---|---|
| **proot-distro** (Termux) | slow: every syscall is ptrace'd | no / no | nothing |
| **chroot** (this repo) | native | no / no | root |
| **Droidspaces / LXC** | native | yes / yes | root **plus** a kernel with namespaces, SysV IPC, veth, device cgroup… |

The stock Mint kernel lacks the container features (doc [5](05-kernel-experiments.md)), so chroot is the best option that actually works on this phone.

## Build the rootfs (on your computer)

`scripts/build-rootfs.sh` runs `debootstrap` for Debian 13 arm64 inside a Docker container and bakes in everything Android needs:

- **user `user`**: in `sudo` without a password, with no password set. Login is by SSH key only.
- **Android network groups `aid_inet` (3003), `aid_net_raw` (3004), `aid_net_admin` (3005)**: the kernel has `CONFIG_ANDROID_PARANOID_NETWORK`, so only members of these groups may open sockets. `user` and apt's `_apt` user are added to them; without that, `apt update` and `curl` fail as non-root.
- **OpenSSH** on port 2222, `PasswordAuthentication no`, `PermitRootLogin no`, `UsePAM no`. Host keys are generated on the phone on first start, so the tarball carries none.
- **Locales** `en_US.UTF-8` and `tr_TR.UTF-8`, timezone Europe/Istanbul (edit the script for yours), plus `git curl wget htop nano less iproute2 iputils-ping procps bash-completion`.

```bash
cd scripts
cp ~/.ssh/id_ed25519.pub authorized_keys
docker run --rm --privileged --platform linux/arm64 -v "$PWD":/work debian:trixie bash /work/build-rootfs.sh
# -> debian13-arm64.tar.gz (~120 MB, ~370 MB extracted)
```

On Apple Silicon this runs natively. On x86, Docker emulates arm64 with QEMU, which works but is slower.

## Install on the phone

Plug the phone in over USB with adb root granted (see [doc 2](02-root-magisk.md#5-grant-adb-root)), then:

```bash
./install.sh debian13-arm64.tar.gz
```

The script:
- extracts the rootfs to `/data/local/debian/rootfs`
- installs the helpers to `/data/local/debian/bin`
- installs the boot service to `/data/adb/service.d/debian.sh`
- adds a `debian` command to Termux, if Termux has been opened once
- starts everything

Run it again without arguments to update the scripts; your Debian is kept.

## Connect

**From your computer (Wi-Fi):**

```bash
ssh -p 2222 user@<phone-ip>
```

or add this to `~/.ssh/config` and just type `ssh a50`:

```
Host a50
  HostName 192.168.x.y      # the phone's Wi-Fi IP; set a DHCP reservation on your router so it doesn't change
  Port 2222
  User user
```

VS Code's Remote-SSH works with the same host entry.

**On the phone (Termux):** `debian` opens a user shell, `debian root` a root shell. The first time, Magisk asks whether Termux may use root.

> SSH is only up while the phone is **on a charger**. On battery, Debian is paused to save power; see [doc 4](04-power-and-charging.md). The Termux `debian` command works either way.

## Inside Debian

- `sudo apt install …`: everything in Debian's arm64 archive works.
- The phone's internal storage is at `/sdcard`. It is FUSE-mounted and `noexec`, so keep code in `~`.
- No systemd. For something that has to keep running, see [doc 10](10-services.md).
- `hostname` shows `localhost`: the chroot shares Android's UTS namespace.
- `uptime`'s load average looks huge (15–25) even when idle. That comes from Samsung's kernel threads. `top` shows the CPUs almost entirely idle.

## How it works (the helper scripts)

`mount.sh` sets up the chroot in the **global** mount namespace (`nsenter -t 1 -m`), so every shell and app sees the same mounts:

| Mount | Why |
|---|---|
| rootfs bind-mounted onto itself, remounted `suid,dev,exec` | `/data` is `nosuid,nodev`; without this, `sudo` and device nodes don't work |
| `proc`, `sysfs`, `/dev` (bind), `devpts`, `/dev/shm` (tmpfs) | the usual |
| `/storage/emulated/0` → `/sdcard` | your files |
| writes `/etc/resolv.conf` (1.1.1.1, 8.8.8.8, `single-request`) | Android has no resolv.conf to copy |

`enter.sh` runs `chroot … su - user`. `sshd.sh` generates the host keys once and starts `sshd`. `services.sh` starts runit's services, if runit is installed.

## Pitfalls we hit (so you don't)

- **`sshd` refuses a locked account.** `passwd -l user` puts a `!` in the password field. With `UsePAM no`, OpenSSH then rejects **even key logins** with a bare "Permission denied (publickey)". Use `usermod -p '*' user` instead (no password, not locked). The build script does this.
- **`mountpoint` doesn't work for self bind-mounts.** A directory bind-mounted onto itself has the same `st_dev` as before, so `mountpoint -q` says "not mounted". Our first `mount.sh` therefore stacked a new mount on every run: 100+ duplicates in an hour. `mount.sh` checks `/proc/self/mountinfo` instead.
- **apt fails as `_apt`** without `aid_inet`, as described above.
- **Writing into Termux's files from root:** set the owner to Termux's uid **and** copy the SELinux label from a Termux file (`chcon "$(ls -Z …/bash | cut -d' ' -f1)"`). Otherwise Termux can't execute the file. `install-phone.sh` does this.

## Uninstall

```bash
adb shell su -c 'rm /data/adb/service.d/debian.sh'   # stop it from starting at boot
adb reboot                                            # cleanly drops all mounts
adb shell su -c 'rm -rf /data/local/debian'          # only after the reboot, so nothing is still mounted
```

Next: [power and charging](04-power-and-charging.md).
