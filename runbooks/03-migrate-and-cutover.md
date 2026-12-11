# Runbook: Move a service to new hardware and cut DNS over

**When to use:** the old server is out of support, out of disk, or out of luck,
and the services must move without a long outage.

**Time:** 1–3 hours, most of it preparation.
**Risk:** medium. The whole point of this runbook is that it is reversible.

---

## 0. Write the plan before touching anything

Include: the recommendation (rebuild vs containerise), the step list, how you
will check each step, and the rollback. Keep the old machine intact as the
rollback until the new one has run clean for a while.

**Downtime is a business decision.** Say what it costs before you choose it.

## 1. Build the new machine to match, not to "best practice"

Recreate accounts with the **same numeric IDs** as the old server, or file
ownership will silently change:

```sh
getent passwd | awk -F: '$3>=1000 && $3<65534'
getent group
groupadd -g 1001 office
useradd -u 1001 -g 1002 -G 1001 -m -s /usr/sbin/nologin carla
```

## 2. Move the data with IDs preserved

```sh
rsync -a --numeric-ids /srv/office/ newhost:/srv/office/
```

`--numeric-ids` is the important flag: without it, names are mapped through the
destination's passwd database and mismatched accounts become `nobody`.

For databases, dump and import rather than copying the data directory:

```sh
mysqldump --single-transaction db | gzip > /tmp/db.sql.gz
zcat /tmp/db.sql.gz | mysql db
```

## 3. Move credentials without resetting them

Samba password hashes can be exported and imported, so users keep their
passwords:

```sh
pdbedit -L -w > /tmp/smbusers.txt          # on the old host
pdbedit -i smbpasswd:/tmp/smbusers.txt     # on the new host
pdbedit -L                                  # verify both accounts
```

## 4. Test by IP before you touch DNS

```sh
curl -H 'Host: inventory.example.lan' http://10.0.0.20/
smbclient -L 10.0.0.20 -N
```

If this fails, stop. DNS is not the problem yet.

## 5. Cut over at the name layer

Change the DNS records (or hosts overrides) to the new address. Then, on
clients:

```sh
net cache flush
resolvectl flush-caches
```

## 6. Verify that the *new* machine answered

A 200 response is not proof. Prove identity:

```sh
# on the new host
tail -5 /var/log/nginx/access.log     # should show the client's IP
```

And for file transfer: write a file by name and confirm it lands on the new
host's disk. If the share listing still shows the old server's string, you are
still talking to the old box.

## 7. Retire, don't delete

Shut the old VM down and leave it. It is the rollback, and it costs nothing but
disk. Delete it after a few clean weeks.

## Rollback

1. Power the old host back on.
2. Point the DNS records back.
3. `net cache flush` on clients.

If steps 1–6 were done as written, rollback loses nothing — the old host was
never modified.

---

**The failure this runbook exists to prevent:** DNS says the new server, the
client still talks to the old one, everything "looks fine" on the new box, and
the only symptom is that changes don't appear. Always verify by log, never by
status code alone.
