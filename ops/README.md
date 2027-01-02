# Homelab operations

## Visual workspace

Open [`workspace/index.html`](workspace/index.html) for the static operations-room prototype and its [data and safety notes](workspace/README.md). It shows the service map, ticket queue, and quota-aware agent roster. The indicators are demo content, not live monitoring.

## Windows uptime window

The lab runs while the Windows host is on and the user is signed in. Windows Task Scheduler runs the startup, health, and encrypted-copy jobs at logon and every two hours. This is an uptime window, not an always-on service. Missed checks run when Windows is available again.

`ops/windows/Install-HomelabTasks.ps1` copies the tracked scripts to `%LOCALAPPDATA%\HomelabOps` and registers three user-level tasks:

- **Homelab 9-to-5 startup** starts pfSense first and Ubuntu after it, if they are not already running. It defers startup when less than 4 GiB of host memory is available.
- **Homelab health and daily report** checks the VM process list and the documented web/metrics endpoints. It writes JSON status and a Markdown report under `D:\HomelabBackups`.
- **Homelab encrypted backup copy** pulls the Restic repository only when it changes and retains the three newest encrypted archives on D:.

The tasks run with the current user's normal privileges. The startup task needs VMware Workstation and VMnet1 available. If the memory threshold defers startup, it tries again on the next two-hour tick or sign-in.

Windows uses the host's local timezone. The Ubuntu host itself is set to UTC, so scheduled Linux work must specify `America/Toronto` explicitly. Longueuil uses the same time zone.

## Local files and access

- Runtime scripts: `%LOCALAPPDATA%\HomelabOps`
- Restricted SSH private keys: `%LOCALAPPDATA%\HomelabOps\Secrets`
- Encrypted repository copies, health reports, and operational log: `D:\HomelabBackups`
- Ubuntu VM: `192.168.100.11`; pfSense VM: `192.168.100.1`

The PC-copy key is forced on Ubuntu to run only `/usr/local/sbin/homelab-backup send`; its output is an encrypted Restic repository. Do not replace it with a general shell key. The current monitoring report uses HTTP health endpoints; it does not yet provide authenticated Docker, backup-history, or security-event detail.

## Phone monitoring

Uptime Kuma is running on Ubuntu at port 3002. The VMware VMnet1 network is host-only, so the phone cannot safely reach it just by joining home Wi-Fi. Do not forward port 3002 from the internet. Its published port is bound to `192.168.100.11` only, not the Ubuntu VM's second `192.168.30.50` interface. The previous Compose file is saved on Ubuntu as `/opt/homelab/uptime-kuma/docker-compose.yml.pre-tailscale.bak` for rollback. Tailscale Serve exposes it on port 8180 to the tailnet only (`http://ubuntu-srv:8180`). The tailnet is not currently serving it over HTTPS; access remains encrypted through Tailscale.

Tailscale is installed and the Ubuntu node is authorized. Do not advertise the whole VMnet1 subnet or enable Funnel. The self-hosted ntfy service is running with anonymous access denied and a single authenticated alert topic. Uptime Kuma is configured to send to it, and that channel is attached to existing monitors. On Android, install Tailscale and the ntfy app, sign into the same tailnet, then add server `http://ubuntu-srv:8081` and enter the credentials and topic stored in your encrypted KeePass database. Keep notification bodies free of credentials and other sensitive data.

Admin pages should require unique credentials and MFA where supported, disable public registration, and stay reachable only from host-only or VPN paths. Do not publish admin ports through pfSense, a reverse proxy, or a router port forward. Recheck bindings and access rules after network or Compose changes. The Windows report files are available locally when the host is on.

## Scope of automation

The scheduled jobs collect status and copy encrypted backups. They do not update packages, edit firewall rules, rotate passwords, restart failed services, or make autonomous changes. Use a reviewed ticket and a backup/rollback plan before those operations. AI security/sysadmin review remains an on-demand T3/Claude session so it does not consume model quota while the host is idle.

## Roster

The workplace simulation can grow independently of VM count. Start with ten synthetic employee records and a few departments; add no employee-specific desktop VMs. Store synthetic-only roster data under `ops/people/` when it is defined.
