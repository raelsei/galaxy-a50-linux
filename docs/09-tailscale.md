# 9. Reach it from anywhere with Tailscale

With the [Tailscale](https://tailscale.com) Android app, the phone gets a fixed name and a fixed `100.x.y.z` address on your tailnet. `ssh a50` and `a50-desktop` then work from home, from mobile data or from anywhere else. You don't need a DHCP reservation, port forwarding or a public IP. At home Tailscale connects the devices directly over the LAN, so it isn't slower.

## Why the Android app, not Tailscale inside Debian

- The chroot shares Android's network stack. Once the app is connected, sshd in Debian (which listens on all addresses) is reachable on the phone's Tailscale address with no extra setup.
- `tailscaled` inside the chroot would fight Android's policy routing (netd) for the routes. It would also be frozen with the rest of Debian on battery.
- Cost: Android has one VPN slot. While Tailscale holds it, PCAPdroid, NetGuard and other VPN-based apps can't run.

## Setup

1. Install **Tailscale** from Play Store (Tailscale Inc., about 10 MB). Open it, tap *Get Started* and allow the VPN connection request.
2. Log in with the same account your computer uses. On the login page, *QR code* shows a `login.tailscale.com/a/…` link. Opening that link in a browser where you're already signed in to Tailscale and pressing **Connect** adds the phone, so you don't have to type a password on the phone.
3. **Settings → Connections → More connection settings → VPN → Tailscale ⚙ → Always-on VPN: on.** Leave *Block connections without VPN* **off**, or the phone loses internet whenever Tailscale is down.
   `settings put secure always_on_vpn_app …` over adb is **not** enough. The setting gets written, but the VPN service ignores it until reboot (`dumpsys connectivity` still shows `alwaysOn=false`). Use the Settings screen.
4. Exempt it from battery optimisation, so Doze doesn't stop it:
   ```bash
   adb shell dumpsys deviceidle whitelist +com.tailscale.ipn
   ```

## SSH config on the computer

The phone shows up as `galaxy-a50` (MagicDNS). Point `a50` at it, and keep the Wi-Fi IP as a fallback for when Tailscale is off on the computer:

```
Host a50
  HostName galaxy-a50
  HostKeyAlias a50
  Port 2222
  User user

Host a50-lan
  HostName 192.168.x.y
  HostKeyAlias a50
  Port 2222
  User user
```

`HostKeyAlias a50` makes every route check the phone's one host key, whether it goes over Tailscale, LAN or USB, so you don't get a new "unknown host" prompt per address. If you already connected over the LAN, copy that entry to the alias:

```bash
ssh-keygen -F '[192.168.x.y]:2222' | grep -v '^#' | sed -E 's/^[^ ]+ /a50 /' >> ~/.ssh/known_hosts
```

`a50-desktop` uses `a50`, so it goes over Tailscale. `a50-desktop usb` reads the same alias and still uses the cable. `A50_HOST=a50-lan a50-desktop` forces the LAN route.

## Check

```bash
tailscale ping galaxy-a50      # "via 192.168.x.y:…" = direct LAN path, "via DERP" = relayed
ssh a50 'echo $SSH_CONNECTION' # third field is the phone's 100.x address
```

**Tested:** joining the tailnet, SSH and the VNC tunnel over Tailscale, and the USB route with the shared host key. Over the home LAN, `tailscale ping` went direct (not via DERP).

After a reboot (no screen lock set) Tailscale reconnected by itself, about 20 s after SSH was up on the Wi-Fi address.

**Not tested yet:** access from outside home (mobile data), a reboot with a screen lock, and key expiry. By default a device has to log in again after 180 days. For an always-on box you can disable key expiry for this machine in the admin console (*Machines → … → Disable key expiry*).

Next: [keep a service running](10-services.md).
