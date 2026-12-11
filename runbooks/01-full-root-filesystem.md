# Runbook: Triage a full root filesystem

**When to use:** a service won't start, writes fail, or `df` shows a filesystem
above 95%. Symptoms are often a database that "suddenly" stopped or a log that
stopped rotating — the real cause is no free space.

**Time:** 10–20 minutes.
**Risk:** low, if you do not delete anything until you know what it is.

---

## 1. Confirm and locate

```sh
df -hT -x tmpfs -x devtmpfs
```

Note *which* filesystem is full. Then find what is using it:

```sh
du -x -d2 -h / | sort -h | tail -20
```

`-x` keeps you on one filesystem (otherwise you measure mounted disks too, and
get nonsense). Drill down on the biggest directory.

## 2. Before deleting anything, ask why

Common causes, in the order they actually happen:

1. **Logs** — `journalctl --disk-usage`, `/var/log/*`. Safe to vacuum:
   `journalctl --vacuum-size=200M`
2. **A disk that should be mounted isn't.** This is the one people miss.
3. **Backups writing to the root disk** because of (2), with no retention.
4. **Package cache** — `apt-get clean` is safe.
5. **A deleted-but-open file** still held by a process:
   `lsof +L1 | head` — the space returns only when the process restarts.

Check cause 2 explicitly:

```sh
grep -vE '^\s*#|^\s*$' /etc/fstab
blkid
findmnt -A
```

If `fstab` names a UUID that `blkid` doesn't show, or a mountpoint with no
device, that is your answer.

## 3. Fix the mount, do not "clean up"

If a disk exists but isn't mounted:

```sh
mkdir -p /mnt/check
mount -o ro /dev/sdX /mnt/check     # prove it mounts and see what's on it
```

Then move the misplaced data onto the real disk **before** deleting the copy on
root. Never `rm` first.

```sh
mount /dev/sdX /mnt/check
mv /path/on/root/* /mnt/check/
umount /mnt/check
```

Correct `/etc/fstab`, then:

```sh
systemctl daemon-reload     # regenerate the .mount unit from fstab
systemctl reset-failed var-backups-shop.mount 2>/dev/null
mount -a
findmnt /path
```

`daemon-reload` matters: systemd caches generated mount units, and a stale unit
will keep tearing down a manual mount.

## 4. Verify

```sh
df -hT /
systemctl status <the service that was failing>
```

Restart the dependency chain in order (database, then app, then proxy), not all
at once — otherwise you can't tell which one was the problem.

## 5. Then fix the cause

Free space is the repair. The cause is:

- wrong UUID in `fstab` (fix it, and check it after every disk change)
- no retention on backups (add one, and never apply it silently)
- something writing to the wrong path (fix the path, not the quota)

---

**Worst mistake to avoid:** `find ... -mtime +N -delete` on a backup directory to
"reclaim space". It works, it is irreversible, and it deletes the history you
will be asked for. Move, verify, then decide.
