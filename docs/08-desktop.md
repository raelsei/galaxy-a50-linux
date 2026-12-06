# 8. Optional desktop over VNC (off by default)

A light LXQt desktop that you open from your computer only when you need it. Nothing starts at boot. Close it and the memory comes back.

```bash
a50-desktop          # on the Mac: start it on the phone, tunnel, open Screen Sharing (over `ssh a50`: LAN or Tailscale, doc 9)
a50-desktop usb      # the same over the USB cable (adb forward), no Wi-Fi needed
a50-desktop stop     # stop it on the phone, close the tunnel (a50-desktop usb stop over USB)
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
  tigervnc-standalone-server tigervnc-tools dbus-x11 fonts-dejavu-core x11-utils breeze-icon-theme qt6-svg-plugins xdg-utils'

# 2. LXQt settings for a chroot (see "Chroot fixes" below)
ssh a50 'mkdir -p ~/.config/lxqt ~/.config/autostart && cd ~/.config
printf "[General]\nwindow_manager=openbox\n" > lxqt/session.conf
printf "[panel1]\nplugins=fancymenu,desktopswitch,quicklaunch,taskbar,statusnotifier,tray,worldclock,showdesktop\n\n[quicklaunch]\napps\\\\1\\\\desktop=/usr/share/applications/qterminal.desktop\napps\\\\2\\\\desktop=/usr/share/applications/pcmanfm-qt.desktop\napps\\\\3\\\\desktop=/usr/share/applications/featherpad.desktop\napps\\\\size=3\n" > lxqt/panel.conf
printf "[Desktop Entry]\nHidden=true\n" > autostart/lxqt-policykit-agent.desktop
printf "[General]\n__userfile__=true\n\n[Screensaver]\nlock_command=true\n" > lxqt/lxqt.conf
mkdir -p pcmanfm-qt/lxqt && printf "[Desktop]\nDesktopShortcuts=Home\nWallpaper=/usr/share/lxqt/wallpapers/waves-logo.png\nWallpaperMode=stretch\n\n[Places]\nHiddenPlaces=computer:///, network:///\n" > pcmanfm-qt/lxqt/settings.conf
mkdir -p ~/.local/share/applications && for a in lxqt-lockscreen lxqt-suspend lxqt-hibernate lxqt-reboot lxqt-shutdown lxqt-config-brightness; do
  printf "[Desktop Entry]\nType=Application\nName=%s\nNoDisplay=true\n" $a > ~/.local/share/applications/$a.desktop; done'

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
- **Over USB:** `a50-desktop usb` runs `adb forward tcp:2222 tcp:2222` and connects SSH to `localhost` with the phone's known host key (the `HostKeyAlias` from the `a50` entry, or its Wi-Fi address), so there's no new host-key prompt. Needs USB debugging on. It works with Wi-Fi off, and the phone charges from the Mac meanwhile (the service fixes the USB-C power role, see doc 4). Switching between Wi-Fi and USB drops the old tunnel.
- Default size is 1600x900. For another size, stop it and run `ssh a50 GEOMETRY=1920x1080 desktop start`, then `a50-desktop`.
- On the phone: `desktop status` shows whether it runs and its memory.
- **On Linux:** the script uses `pbcopy` and `open`, which are macOS-only. Open the tunnel the same way and point any VNC viewer at it: `vncviewer localhost::5901`.

## Chroot fixes

A chroot has no gvfs, udisks, PulseAudio or polkit daemon. Out of the box, LXQt then shows broken parts, which step 2 removes:

| Symptom | Cause | Fix |
|---|---|---|
| "Operation not supported" when opening *Computer* / *Network* (desktop or file manager side pane) | `computer:///`, `network:///` (and Trash) need gvfs | desktop shortcuts: Home only, and `HiddenPlaces` in the side pane. If the desktop files were already created, delete `~/Desktop/computer.desktop` and `network.desktop`. We did not install gvfs: it pulls in udisks2 and udev (~55 MB), and udisks2 has no business touching Android's block devices |
| No icons, no menu button | no icon theme installed; the menu button is an SVG and Qt can't draw it without `qt6-svg-plugins` | `breeze-icon-theme` (LXQt's default theme name) + `qt6-svg-plugins` |
| Red X in the panel | volume plugin, no sound server | drop `volume` and `mount` from the panel |
| polkit errors in `lxqt.log` | no polkitd | don't autostart `lxqt-policykit-agent` |
| "Screen Saver Error" from *Lock screen* (the only button left enabled in the Leave dialog) | no screensaver; locking is pointless anyway, VNC has its own password | `lock_command=true` (does nothing) and hide the lock entry |
| Suspend / Hibernate / Reboot / Shutdown / Brightness in the menu | no logind, no backlight. The power buttons are already greyed out in the Leave dialog, so they can't touch Android | hidden from the menu (`NoDisplay=true`) |
| `btop`: "No UTF-8 locale detected", Turkish/accented text at risk | sshd runs with `UsePAM no`, so `/etc/default/locale` was never loaded and every SSH session (and the desktop) ran in the `C` locale | `SetEnv LANG=en_US.UTF-8` in `/etc/ssh/sshd_config.d/a50.conf` (already in `build-rootfs.sh`; on an older install add it and restart sshd) |

The quick-launch buttons (terminal, files, editor) are there because the panel is empty otherwise.

## Notes

- **On battery, the desktop freezes** with the rest of Debian (see [doc 4](04-power-and-charging.md)). The VNC window hangs, then resumes where it was when you plug in.
- **`user` is uid 1000, which on Android is also the `system` uid.** So `desktop` never selects processes by uid alone: `stop` and `status` pick only processes whose environment has `DISPLAY=:1`, plus `Xtigervnc` itself. Don't use `pkill -u user` on the phone; it would hit Android system services.
- **Deleting in the file manager is permanent.** There is no Trash without gvfs; it asks "delete the selected file(s)?" first. Answer carefully.
- **Logout** (menu → Leave → Logout) ends the session but leaves the VNC server up; the next `a50-desktop` starts a fresh session on it. `a50-desktop stop` stops everything.
- No web browser is installed. `firefox-esr` works but is heavy with software rendering.
- Logs: `~/.vnc/xvnc.log` and `~/.vnc/lxqt.log`. The only noise left is a harmless "Fallback Icon Theme (Oxygen) not found".

**Tested:** start and stop, memory before and after, the SSH tunnel with the VNC handshake (`RFB 003.008`, VncAuth only), install step 2 run on an empty config, and every menu app launched one by one (screenshots checked: no error dialogs; Turkish file names and text render correctly; logout then restart works). We haven't yet checked how smooth the Screen Sharing session feels in daily use.
