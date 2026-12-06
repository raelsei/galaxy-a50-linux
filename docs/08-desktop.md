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
# 1. packages (~190 MB, ~75 of it Breeze icons). --no-install-recommends keeps it small, so the window
#    manager, the icon theme and Qt's SVG plugin (the panel's menu button is an SVG) are listed explicitly
ssh a50 'sudo apt install -y --no-install-recommends lxqt-core openbox qterminal pcmanfm-qt featherpad \
  tigervnc-standalone-server tigervnc-tools dbus-x11 fonts-dejavu-core x11-utils breeze-icon-theme qt6-svg-plugins'

# 2. LXQt settings for a chroot (see "Chroot fixes" below)
ssh a50 'mkdir -p ~/.config/lxqt ~/.config/autostart && cd ~/.config
printf "[General]\nwindow_manager=openbox\n" > lxqt/session.conf
printf "[panel1]\nplugins=fancymenu,desktopswitch,quicklaunch,taskbar,statusnotifier,tray,worldclock,showdesktop\n\n[quicklaunch]\napps\\\\1\\\\desktop=/usr/share/applications/qterminal.desktop\napps\\\\2\\\\desktop=/usr/share/applications/pcmanfm-qt.desktop\napps\\\\3\\\\desktop=/usr/share/applications/featherpad.desktop\napps\\\\size=3\n" > lxqt/panel.conf
printf "[Desktop Entry]\nHidden=true\n" > autostart/lxqt-policykit-agent.desktop
mkdir -p pcmanfm-qt/lxqt && printf "[Desktop]\nDesktopShortcuts=Home\nWallpaper=/usr/share/lxqt/wallpapers/waves-logo.png\nWallpaperMode=stretch\n" > pcmanfm-qt/lxqt/settings.conf'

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

## Chroot fixes

A chroot has no gvfs, udisks, PulseAudio or polkit daemon. Out of the box, LXQt then shows broken parts, which step 2 removes:

| Symptom | Cause | Fix |
|---|---|---|
| "Operation not supported" when opening *Computer* / *Network* on the desktop | `computer:///`, `network:///` (and Trash) need gvfs | desktop shortcuts: Home only. If they were already created, delete `~/Desktop/computer.desktop` and `network.desktop` |
| No icons, no menu button | no icon theme installed; the menu button is an SVG and Qt can't draw it without `qt6-svg-plugins` | `breeze-icon-theme` (LXQt's default theme name) + `qt6-svg-plugins` |
| Red X in the panel | volume plugin, no sound server | drop `volume` and `mount` from the panel |
| polkit errors in `lxqt.log` | no polkitd | don't autostart `lxqt-policykit-agent` |

The quick-launch buttons (terminal, files, editor) are there because the panel is empty otherwise.

## Notes

- **On battery, the desktop freezes** with the rest of Debian (see [doc 4](04-power-and-charging.md)). The VNC window hangs, then resumes where it was when you plug in.
- **`user` is uid 1000, which on Android is also the `system` uid.** So `desktop` never selects processes by uid alone: `stop` and `status` pick only processes whose environment has `DISPLAY=:1`, plus `Xtigervnc` itself. Don't use `pkill -u user` on the phone; it would hit Android system services.
- Logs: `~/.vnc/xvnc.log` and `~/.vnc/lxqt.log`.

**Tested:** start and stop, memory before and after, the SSH tunnel with the VNC handshake (`RFB 003.008`, VncAuth only), and install step 2 run on an empty config (screenshot checked: wallpaper, menu button, icons, launchers, no error dialogs). We haven't yet checked how smooth the Screen Sharing session feels in daily use.
