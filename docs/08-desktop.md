# 8. Optional desktop over VNC (off by default)

A light LXQt desktop that you open from your computer only when you need it. Nothing starts at boot. Close it and the memory comes back.

```bash
a50-desktop          # on the Mac: start it on the phone, tunnel, open Screen Sharing
a50-desktop stop     # stop it on the phone, close the tunnel
```

## Why LXQt in VNC (and not Hyprland)

- **Wayland compositors (Hyprland, Sway, GNOME, KDE Plasma Wayland) won't run.** They need a DRM/KMS GPU device. In the chroot, the Mali GPU and the display belong to Android, and there's no usable Linux Mali driver.
- **What works is an X server that draws in memory**: TigerVNC's `Xtigervnc`. Everything is software-rendered, so pick a light desktop. LXQt with the Openbox window manager is about 225 MB RSS (shared libraries counted). The phone's free memory dropped only about 80 MB while it was running.
- **Termux:X11 isn't needed for this.** It shows X on the phone's own screen. Here the screen is on your computer.

## Security: no network port

`Xtigervnc` runs with `-rfbport -1`, so it opens **no TCP port**. It listens on a unix socket, `~/.vnc/vnc.sock`, mode 0600, inside Debian. The only way in is through SSH (`ssh -L 5901:/home/user/.vnc/vnc.sock`), with your SSH key. Neither the LAN nor other Android apps can reach it. A VNC password (VncAuth) sits on top, because macOS Screen Sharing insists on one.

## Install

On the computer, from `scripts/`, with the chroot already set up ([doc 3](03-debian-chroot.md)) and `ssh a50` working:

```bash
# 1. packages (~115 MB). --no-install-recommends keeps it small, so openbox is listed explicitly
ssh a50 'sudo apt install -y --no-install-recommends lxqt-core openbox qterminal pcmanfm-qt featherpad \
  tigervnc-standalone-server tigervnc-tools dbus-x11 fonts-dejavu-core x11-utils'

# 2. tell LXQt to use openbox (it has no window manager otherwise)
ssh a50 'mkdir -p ~/.config/lxqt && printf "[General]\nwindow_manager=openbox\n" > ~/.config/lxqt/session.conf'

# 3. the desktop start|stop|status command
ssh a50 'sudo tee /usr/local/bin/desktop >/dev/null && sudo chmod 755 /usr/local/bin/desktop' < debian/desktop

# 4. a random VNC password (VNC uses at most 8 characters), kept on the computer and hashed on the phone
mkdir -p ~/.config/a50 && (umask 077; LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 8 > ~/.config/a50/vnc-password)
ssh a50 'mkdir -p ~/.vnc && umask 077 && vncpasswd -f > ~/.vnc/passwd' < ~/.config/a50/vnc-password

# 5. the Mac launcher
mkdir -p ~/.local/bin && cp mac/a50-desktop ~/.local/bin/   # ~/.local/bin must be in your PATH
```

## Use

- `a50-desktop` copies the VNC password to the clipboard and opens `vnc://localhost:5901` in Screen Sharing. Paste it the first time and tick "Remember this password in my keychain".
- Default size is 1600x900. For another size, stop it and run `ssh a50 GEOMETRY=1920x1080 desktop start`, then `a50-desktop`.
- On the phone: `desktop status` shows whether it runs and its memory.
- **On Linux:** the script uses `pbcopy` and `open`, which are macOS-only. Open the tunnel the same way and point any VNC viewer at it: `vncviewer localhost::5901`.

## Notes

- **On battery, the desktop freezes** with the rest of Debian (see [doc 4](04-power-and-charging.md)). The VNC window hangs, then resumes where it was when you plug in.
- **`user` is uid 1000, which on Android is also the `system` uid.** So `desktop` never selects processes by uid alone: `stop` and `status` pick only processes whose environment has `DISPLAY=:1`, plus `Xtigervnc` itself. Don't use `pkill -u user` on the phone; it would hit Android system services.
- Logs: `~/.vnc/xvnc.log` and `~/.vnc/lxqt.log`.

**Tested:** start and stop, memory before and after, and the SSH tunnel with the VNC handshake (`RFB 003.008`, VncAuth only). We haven't yet checked how smooth the Screen Sharing session feels in daily use.
