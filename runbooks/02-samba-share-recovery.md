# Runbook: Recover an unreachable Samba share

**When to use:** users can't open the shared folder, but the server is up and
reachable. Browsing may still appear to work.

**Time:** 5–15 minutes.
**Risk:** low.

---

## 1. Is the daemon actually serving?

```sh
systemctl is-active smbd nmbd
systemctl status smbd --no-pager -l
```

`inactive` alone doesn't tell you why. Look at the `Loaded:` line:

```
Loaded: masked (Reason: Unit smbd.service is masked.)
```

**Masked is not stopped.** A masked unit is symlinked to `/dev/null` — someone
deliberately disabled it, and `systemctl start` will refuse until you unmask it.
That distinction is the whole runbook: `inactive` → start it; `masked` → ask
why it was masked, then unmask.

```sh
systemctl unmask smbd
systemctl enable --now smbd
```

## 2. Is the configuration valid?

```sh
testparm -s
```

`testparm` prints the effective config and warns about problems. Warnings about
`ROLE_STANDALONE` are usually fine; "Unknown parameter" is not.

## 3. Does the share exist and is it readable by the right people?

```sh
ls -ld /srv/office
namei -l /srv/office/Subdirectory
```

`namei -l` walks the path and shows permissions at every level — a share that
is 2770 at the bottom but 700 at the top is unreachable, and `ls` on the final
directory alone won't show you that.

Then confirm the config's group matches the directory's group:

```sh
grep -A5 '^\[office\]' /etc/samba/smb.conf
getent group office
```

## 4. Test locally before blaming the network

```sh
smbclient -L localhost -N
smbclient //localhost/office -U carla
```

If localhost works and remote doesn't, the problem is the network or name
resolution, not Samba.

## 5. After a DNS or IP change, flush the client cache

This one costs an hour if you don't know it. Samba clients cache name-to-address
mappings in `gencache.tdb`, **independently of DNS**. You can fix DNS perfectly
and watch clients keep connecting to the old server.

```sh
net cache flush
```

On the client. Every time you move a file server.

Also check the NetBIOS name, not just DNS — SMB may resolve a bare hostname by
broadcast even when DNS is correct:

```sh
nmblookup shop01
```

---

**Verification:** from the client, list the shares and write a disposable file:

```sh
smbclient -L shop01 -N
echo test > /tmp/t.txt
smbclient //shop01/scanner -N -c "put /tmp/t.txt t.txt"
```

Then confirm the file exists on the server. A successful `put` that you can't
find on disk means you wrote to the wrong machine — which is exactly what a
stale cache does.
