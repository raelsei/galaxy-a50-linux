# Galaxy A50: a real Debian next to Android

A rooted Galaxy A50 running **Fresh 6.5.3 (One UI 6.1.1 / Android 14)**, with a full **Debian 13** you can SSH into from your computer. It runs only while the phone is on a charger, and then it draws from the adapter instead of the battery.

All of this was done and tested on one SM-A505F in December 2026. Every step here is one we actually ran. Where something failed or wasn't tested, we say so.

```
$ ssh a50
user@localhost:~$ cat /etc/debian_version
13.8
user@localhost:~$ sudo apt install nodejs build-essential   # native arm64, no emulation
```

## What you get

| | |
|---|---|
| **Debian 13 (trixie) arm64** | A chroot with apt, sudo, git and SSH. It runs at native speed: no proot, no VM. |
| **SSH from your computer** | `ssh a50`, key-only, on port 2222. VS Code Remote-SSH works too. |
| **Termux shortcut** | Type `debian` in Termux for a shell on the phone itself. |
| **Charger-aware service** | **On charger:** Debian runs, the phone stays awake with the screen off, and the battery sits idle at 0 mA because the phone runs from the adapter. **On battery:** SSH and Debian background jobs are paused (SIGSTOP) and resume when you plug back in. |
| **Optional desktop** | LXQt in VNC, off by default. `a50-desktop` on the Mac starts it and opens Screen Sharing through an SSH tunnel; no network port is opened. About 225 MB while running. |
| **Tailscale (optional)** | The Android app gives the phone a fixed name; `ssh a50` and the desktop work from anywhere, not only on home Wi-Fi. |
| **Battery protection** | Charging stops at 80%, so the battery isn't kept at 100% all day. |
| **Stable base** | Official Fresh + official Mint kernel + Magisk 31.1. No custom kernel. |

## What does *not* work (and why)

- **Docker / Podman / LXC.** The kernel lacks the features they need: SysV IPC, IPC namespaces, veth/bridge networking, device cgroup. We tried twice to build a kernel with them; both builds failed to boot. The story is in [docs/05-kernel-experiments.md](docs/05-kernel-experiments.md). For Docker images, `udocker` (ptrace-based, slow) might help; we have not tried it.
- **systemd.** A chroot has no init. `runit` keeps services running instead: [docs/10-services.md](docs/10-services.md).
- **PostgreSQL.** It needs System V shared memory, which the kernel lacks (from its requirements; we did not try it).
- **GPU acceleration** for Linux GUI apps. Mali-G72 has no usable Linux driver here, so software rendering (llvmpipe) is the only option. For the same reason Wayland desktops (Hyprland, Sway, ...) can't run; the optional desktop is X11 in VNC.

## Guides

1. [ROM and recovery](docs/01-rom-and-recovery.md): Fresh 6.5.3 + TWRP, including the black-screen-in-TWRP fix
2. [Root with Magisk](docs/02-root-magisk.md): patch the boot image from adb, keep TWRP
3. [Debian chroot](docs/03-debian-chroot.md): build the rootfs, install, connect
4. [Power and charging](docs/04-power-and-charging.md): the 750 ms wakelock trap, USB-C power-role swap, running from the adapter
5. [Kernel experiments](docs/05-kernel-experiments.md): why we gave up on a Docker-capable kernel, and what to try next
6. [Unbrick with Download Mode + Heimdall](docs/06-unbrick-download-mode.md): how we got out of two bootloops from a Mac
7. [Performance and privacy tuning](docs/07-performance.md): Samsung bloat, Google telemetry and Samsung AI we disabled (measured, reversible)
8. [Optional desktop over VNC](docs/08-desktop.md): LXQt on demand, reached only through SSH
9. [Reach it from anywhere with Tailscale](docs/09-tailscale.md): fixed name and address, works off the home network
10. [Keep a service running](docs/10-services.md): start at boot, restart after a crash, without systemd

## Quick start (if your phone already runs Fresh + Magisk)

```bash
git clone https://github.com/raelsei/galaxy-a50-linux && cd galaxy-a50-linux/scripts
cp ~/.ssh/id_ed25519.pub authorized_keys
docker run --rm --privileged --platform linux/arm64 -v "$PWD":/work debian:trixie bash /work/build-rootfs.sh
./install.sh debian13-arm64.tar.gz
ssh -p 2222 user@<phone-wifi-ip>
```

The phone must be on a charger for SSH to be up. Details are in [docs/03-debian-chroot.md](docs/03-debian-chroot.md).

## Repo layout

```
scripts/
  build-rootfs.sh          Debian 13 arm64 rootfs via debootstrap (in Docker)
  install.sh               push + install over adb (re-run to update)
  phone/bin/               mount.sh, enter.sh, sshd.sh, services.sh (live in /data/local/debian/bin)
  phone/service.d/         Magisk boot service: charger-aware start/pause, wakelock, USB-C role fix
  phone/termux-debian      the `debian` command for Termux
  debian/desktop           `desktop start|stop|status` inside Debian (LXQt in TigerVNC on a unix socket)
  mac/a50-desktop          Mac launcher: start, SSH tunnel, Screen Sharing
  tune/                    debloat lists (Samsung, Google, Samsung AI) + revert script
kernel-experiments/        the Droidspaces kernel build that did NOT boot, kept for reference
docs/                      the guides above
```

## Tested setup

- **Device:** SM-A505F (a50dd), Exynos 9610, 6 GB RAM, bootloader binary 9 (`A505FDDS9CWA1`), bootloader unlocked
- **ROM:** Fresh `6.5.3.03` (`FRSH-UP1A_a50_6.5.3.03R_25080301_OFFICIAL`)
- **Kernel:** Mint Beta 1413 (ships with Fresh)
- **Recovery:** TWRP 3.7.1_12-0
- **Root:** Magisk v31.1
- **Host:** macOS on Apple Silicon, Docker Desktop

Other A50 variants (A505FN/GN/U) and other Exynos 9610 phones will probably behave similarly, but we haven't tried them.

## Disclaimer

Unlocking, flashing and rooting can wipe or brick your phone and will trip Knox for good. Back up first; [docs/01](docs/01-rom-and-recovery.md#back-up-first) shows how. You do this at your own risk.

## Credits

- [FreshROMs / TenSeventy7](https://github.com/FreshROMs) for Fresh and the Mint kernel
- [topjohnwu/Magisk](https://github.com/topjohnwu/Magisk)
- TWRP and its A50 maintainers
- [Heimdall](https://git.sr.ht/~grimler/Heimdall) (Benjamin Dobell, Henrik Grimler)
- [ravindu644/Droidspaces-OSS](https://github.com/ravindu644/Droidspaces-OSS) for the kernel config notes and the cgroup patch in `kernel-experiments/patches/`
- [Termux](https://github.com/termux)

License: MIT for our scripts and docs (see [LICENSE](LICENSE)). The kernel patch in `kernel-experiments/patches/` is GPL-2.0, like the kernel itself.
