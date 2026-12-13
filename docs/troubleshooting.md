# Troubleshooting

Known problems on machines set up from this repository, and their fixes.

## The VPN does not connect and Plasma freezes while the Nextcloud mount is offline

**Symptoms.** On KDE Plasma (for example Bazzite), a WireGuard VPN stays in "need auth" and
never asks for its key. The system tray and `plasmashell` stop responding. The Nextcloud server
is only reachable through that VPN, and `rclone-nextcloud.service` mounts it at `~/Nextcloud`.

**Cause.** A deadlock in `kded6`, the KDE background service:

1. The VPN private key is in KWallet, so NetworkManager asks the plasma-nm secret agent for it.
   That agent runs inside `kded6`.
2. The kded module `trashdirnotify` runs `lstat` on `~/Nextcloud/.Trash` on every device event.
   Bringing the VPN interface up or down is such an event.
3. With the VPN down, each lookup in the mount waits about 22 s and then fails. This blocks the
   main thread of `kded6`, so the key request is never answered and the VPN stays down.

The tray (StatusNotifierWatcher) also lives in `kded6`, which is why `plasmashell` stalls.

**Confirm.** While the VPN hangs:

```sh
ps -o pid,wchan:32,cmd -C kded6          # wchan shows request_wait_answer
cat /sys/fs/fuse/connections/*/waiting   # a non-zero count of waiting FUSE requests
```

**Fix.** Turn off the `trashdirnotify` module. The trash keeps working without it.

```sh
kwriteconfig6 --file kded5rc --group Module-trashdirnotify --key autoload false
systemctl --user restart plasma-kded6.service
```

KF6 `kded6` reads `~/.config/kded5rc`; a `kded6rc` file has no effect. If the restart hangs, log
out and log in again. Check the setting with:

```sh
grep -A1 trashdirnotify ~/.config/kded5rc   # shows autoload=false
```
