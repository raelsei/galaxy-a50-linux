# 10. Keep a service running

The chroot has no init, so nothing starts a program at boot or brings it back when it crashes. [runit](https://smarden.org/runit/) does both, and doesn't need to be PID 1 for it.

```bash
sudo apt install --no-install-recommends runit
sudo rm /etc/runit/runsvdir/default/default-syslog     # an empty placeholder
```

`services.sh` (called by the boot service, after `sshd.sh`) starts `runsvdir`, which runs everything linked in `/etc/service`. A service is a folder with a `run` script that stays in the foreground:

```bash
sudo mkdir -p /etc/sv/myapp
sudo tee /etc/sv/myapp/run >/dev/null <<'EOF'
#!/bin/sh
exec 2>&1
exec chpst -u user:user:aid_inet /home/user/myapp --listen 127.0.0.1:8090
EOF
sudo chmod +x /etc/sv/myapp/run
sudo ln -s /etc/sv/myapp /etc/service/     # starts within 5 s, and at every boot
sudo sv status myapp                       # also: sv restart, sv down, sv up
```

- **`aid_inet` is required.** `chpst -u user` alone drops the extra groups, and Android refuses network access to a process outside that group.
- **Listen on `127.0.0.1`** and reach it through SSH: `ssh -N -L 8090:127.0.0.1:8090 a50`. Anything on `0.0.0.0` is open to the whole Wi-Fi.
- **On battery** the services are paused like everything else ([doc 4](04-power-and-charging.md)) and continue when the charger is back.
- **Every process is visible only to root** here: use `sudo ps`, or a running service looks missing.
- **PostgreSQL** needs System V shared memory, which this kernel is built without, so don't expect it to start. SQLite is fine.

## Lookups that take 5 seconds

`curl` to any new host took 5–7 s. glibc sends two DNS questions together (IPv4 and IPv6). On this network one answer seems to get lost, and the resolver waits 5 s before it asks again; asking one at a time avoids it. `mount.sh` now writes `options single-request` into `/etc/resolv.conf`; a lookup went from 5.3 s to 0.25 s.

**Tested** on 2026-12-26 with a PocketBase app: a killed process was back in 1 s, and after `reboot` the phone, SSH and the app were up in about two minutes without touching it. `svc power reboot` from inside the chroot does nothing and says nothing; use `/system/bin/reboot`.
