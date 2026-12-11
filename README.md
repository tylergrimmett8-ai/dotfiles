# IT 186 — Linux Administration Portfolio

My semester of hands-on work: the scripts I use to set up a machine, the same
setup expressed as infrastructure-as-code, the procedures I reach for when
something breaks, and a field guide for walking onto a machine I've never seen.

Everything here was done on live Debian VMs — broken, fixed, documented.

---

## What's here

| Path | What it is |
|---|---|
| `install.sh` | Idempotent bootstrap script: installs my tools, links my dotfiles. Safe to run repeatedly. |
| `ansible/` | The same setup as a declarative playbook — desired state instead of steps. |
| `runbooks/` | Reusable procedures, written after actually doing each job under pressure. |
| `FIELD-GUIDE.md` | *Reading a Stranger's Machine* — the first twenty minutes on a server you didn't build. |
| `.bashrc` | The dotfile `install.sh` and the playbook both install. |

---

## install.sh — imperative

```sh
sudo ./install.sh        # first run: installs and links
sudo ./install.sh        # second run: reports "already", exits 0
```

Shellcheck-clean, `set -euo pipefail`, every action checks its precondition
first. It resolves the repo root from its own location and targets the invoking
user's home when run through `sudo`, so it works from any clone directory.

## ansible/ — declarative

```sh
cd ansible
ansible-playbook -i inventory.ini site.yml --check   # show what would change
ansible-playbook -i inventory.ini site.yml           # converge
ansible-playbook -i inventory.ini site.yml           # changed=0
```

The playbook says *what the machine should look like*: these packages present,
these dotfiles placed, this service enabled and running. Ansible compares that
against reality and only acts on the difference — which is why the second run
changes nothing, where re-running a shell script would redo the work (and, if
written carelessly, break things).

## runbooks/ — the procedures

1. **[Triage a full root filesystem](runbooks/01-full-root-filesystem.md)** —
   when a service dies and `df` is the reason. Includes the failure mode that
   costs a business its backups: a disk that never mounted, so the backups
   filled the root disk instead.
2. **[Recover an unreachable Samba share](runbooks/02-samba-share-recovery.md)** —
   masked versus stopped, `namei -l`, and the `net cache flush` that makes a
   moved file server actually appear to clients.
3. **[Move a service to new hardware and cut DNS over](runbooks/03-migrate-and-cutover.md)** —
   `--numeric-ids`, moving Samba password hashes without resetting them, and
   verifying the cutover by log rather than by status code.

Each is written as a procedure someone else can follow: when to use it, what
to run, how to verify, and what the worst mistake looks like.

## FIELD-GUIDE.md — reading a machine

Nine read-only steps, in order, with the commands to run and what good looks
like: what is it, what is it made of, who has power, what was added, what's
running and failing, what it's listening for, how exposed it is, where the
truth lives, and what to write down before touching anything.

It is written to be usable by a stranger on a machine they've never seen.

---

## How this was built

Every procedure here came out of work on live systems, and every claim in the
write-ups is backed by output from those systems. I used AI tools as a second
reader — to suggest what to look at next, or to challenge my reading — and kept
the ones that survived checking against the machine. The field guide and the
runbooks include the places where that checking changed the answer, because
those are the parts worth trusting.
