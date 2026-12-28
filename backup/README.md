# Backups

An encrypted backup of the lab runs every evening at 9 p.m. Montreal time. If the VM was off, it runs soon after the next start. A copy of the encrypted files goes to a second machine.

| Question | Answer |
| :--- | :--- |
| How much can be lost (RPO)? | One day |
| How long are backups kept? | 7 daily and 4 weekly |
| Where are they? | On the server, and on a PC outside the VM |
| How do I know one failed? | A Discord alert with the reason and the date of the last good backup |
| How do I know they work? | Every run restores itself to a temporary folder and compares each file |

## What is saved

- PostgreSQL dumps for Keycloak and Gitea
- Data for Grafana, Loki, Gitea, Uptime Kuma, Portainer and Nginx Proxy Manager
- Compose files, service configs and network settings

Each container is paused while its files are copied, so nothing changes halfway through. Prometheus history and Grafana plugins are left out, because they can be rebuilt.

## How it works

[`homelab-backup`](homelab-backup) collects the data and hands it to [restic](https://restic.net), which encrypts it and stores only what changed. A systemd [timer](homelab-backup.timer) with `Persistent=true` catches up on missed runs. This replaced a 2 a.m. cron job that had made no backups since 8 November 2026, because the VM was off at that hour.

The PC fetches its copy with an SSH key that can run one command, `homelab-backup send`. The key cannot open a shell, and the files it receives are encrypted.

## Install

On the server:

```bash
sudo bash install.sh
```

On the PC, in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File backup\setup-pc-copy.ps1
```

## Restore

The restored files are readable by root only, so open a root shell first:

```bash
sudo -i
homelab-backup list
homelab-backup restore /root/restore
```

Service data is then in `/root/restore/var/lib/homelab-backup/stage`. For example, to put Grafana back:

```bash
cd /root/restore/var/lib/homelab-backup/stage
docker stop grafana
docker cp - grafana:/var/lib/grafana < grafana.tar
docker start grafana
```

**Restore test, 27 December 2026:** the Keycloak database was restored into a new, empty PostgreSQL container. Realms, users and clients matched the live system.
