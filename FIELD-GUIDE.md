# Reading a Stranger's Machine

A field guide for the first twenty minutes on a server you did not build.

Every command here is read-only. Run them in order, write down what you see,
and **do not change anything until you can explain what you found**. The point
is not to fix the machine — it is to be able to say, with evidence, what it is,
what it does, and what is wrong with it.

> Rule of thumb: if you cannot answer "how would I know?" for a claim you are
> about to make, you have not finished reading.

---

## 1. What is it?

```sh
hostname
cat /etc/os-release
uname -a
uptime
```

`os-release` gives you the distribution and version; `uname -r` gives the
kernel, which often lags the distribution (an old kernel on a new userland is a
patching problem, not a curiosity). `uptime` tells you how long it has been
running — a 400-day uptime is not a virtue, it means it has missed every kernel
patch since then.

Is it a VM or bare metal?

```sh
systemd-detect-virt          # "kvm", "vmware", "none"
```

This matters later: on a VM you can snapshot before you break something. On
bare metal you cannot.

---

## 2. What is it made of?

```sh
free -h
df -hT -x tmpfs -x devtmpfs
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT,UUID
```

Two things to check every time:

- **Is there swap?** `Swap: 0B` on a small box means an out-of-memory kill, not a
  slowdown, is how it will fail.
- **Is every disk mounted?** A block device in `lsblk` with no `MOUNTPOINT` is
  either spare capacity or the reason something is broken. Check `/etc/fstab`
  for what *should* be mounted and compare UUIDs:

```sh
grep -vE '^\s*#|^\s*$' /etc/fstab
blkid
```

A UUID mismatch between `fstab` and the actual filesystem is a silent failure:
the mount is skipped, and everything meant for that disk lands on the root
filesystem instead. This is one of the most common causes of a full root disk.

---

## 3. Who has power?

```sh
getent passwd | awk -F: '$3>=1000 && $3<65534'
getent group sudo
grep -rhvE '^\s*#|^\s*$' /etc/sudoers /etc/sudoers.d/ 2>/dev/null
cat /root/.ssh/authorized_keys
ls -la /home/*/.ssh/ 2>/dev/null
```

Look for accounts that can log in but shouldn't: service accounts with
`/bin/bash`, contractors who left, users in `sudo` nobody remembers adding.

**Read every key in `authorized_keys` and look at its comment field.** The
comment is the only attribution you get. A key ending in `wade@hc-laptop` on a
server whose only admin is you is a finding, not a curiosity.

Then check who has actually been logging in:

```sh
last -a | head -20
lastlog | grep -v 'Never logged'
```

Empty `lastlog` with a populated `authorized_keys` means access is
key-based and silent — exactly the kind you don't notice.

---

## 4. What was added?

The package database is your baseline. Anything not in it was put there by hand.

```sh
dpkg -l | awk '/^ii/{print $2, $3}' | head -50
ls -la /opt /usr/local/bin /usr/local/sbin
systemctl list-unit-files --state=enabled
ls -l /etc/systemd/system/*.service
```

Now look for things that hide:

```sh
find / -xdev -perm -4000 -type f 2>/dev/null          # setuid binaries
find /usr /opt /var -xdev -type f -newermt '-2 years' 2>/dev/null | head
```

Every setuid binary should be explainable. Compare anything suspicious against
its package:

```sh
dpkg -S /path/to/binary        # "no path found" means hand-placed
sha256sum /path/to/binary /bin/bash
```

If a hidden file in a library directory hashes identically to `/bin/bash` and
carries the setuid bit, it is a root shell waiting for anyone who can type its
name. A dot in front of the filename is camouflage, not protection.

---

## 5. What is running, and what is failing?

```sh
systemctl --failed
systemctl list-units --type=service --state=running
systemctl list-timers --all
```

Failed units are the cheapest signal on the machine — someone already told you
where the bodies are. Read the error, not just the unit name.

Hand-installed units are where the interesting things live. Read each one:

```sh
systemctl cat suspicious.service
```

Pay attention to `ExecStart`, `Restart=`, and `WantedBy=`. A unit that runs as
root, restarts forever, and was enabled at boot is a persistence mechanism
whether or not it was meant as one.

Then the scheduled work:

```sh
ls -l /etc/cron.d/ /etc/cron.daily/
cat /etc/cron.d/* 2>/dev/null
crontab -l
```

---

## 6. What is it listening for?

```sh
ss -tulpn
```

Map every listener to a purpose. Anything you cannot name is either a service
nobody documented or a problem. A database listening on `0.0.0.0` when the app
connects over `127.0.0.1` is a gift to the network.

---

## 7. How exposed is it?

```sh
iptables -S 2>/dev/null        # or nft list ruleset
sshd -T | grep -E 'permitrootlogin|passwordauthentication|pubkeyauthentication'
```

`-P INPUT ACCEPT` on every chain means there is no host firewall at all. That
may be fine behind a network firewall and is not fine on a flat office LAN.
Check both — the host and the network — before deciding it is safe.

---

## 8. Where is the truth?

Logs don't lie, but they expire:

```sh
journalctl --since '-7 days' -p err --no-pager | tail -50
journalctl -u <unit> -n 50 --no-pager
ls -la /var/log/
```

Timestamps are evidence. If a service is masked and the symlink is dated the
same minute the database died, that is a story, and you can prove it.

---

## 9. Write it down before you touch it

Before the first change, record:

1. What the machine is and what it is for
2. What is running and what is failing, with the error
3. Who has access and how
4. What was added that shouldn't be there
5. What you are about to change, and how you will undo it

A snapshot first, if you have one. The order of your commands is itself
evidence: a machine that was changed before it was read is a machine whose
problems you no longer understand.
