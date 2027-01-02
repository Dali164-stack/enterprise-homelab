# Agent roles

These are work roles for an active Codex or Claude session. They are not persistent daemons and do not consume model quota while idle. Run them against the latest status report and relevant repository files; keep routine monitoring scripted and local.

| Role | Primary scope | Default permission |
|---|---|---|
| Sysadmin lead | Daily report, ticket priorities, maintenance coordination, handoff | Read and draft; changes go through the workflow |
| Network and security | pfSense, VMnet topology, SSH, firewall exposure, patch risk | Read-only; propose containment and ticket changes |
| Container/SRE | Docker health, resource use, restart behavior, service objectives | Read-only; propose config changes |
| Backup and recovery | Restic timer, copy freshness, retention, restore evidence | Read-only; restore only to a separate test target |
| Identity and access | Keycloak, role mapping, onboarding/offboarding simulation | Read-only; no credential changes without a documented ticket |

The sysadmin lead should consolidate findings rather than launching every role for every check. Delegate only when a question spans enough material to justify the extra quota.

## Security and access role brief

Review the current status report, network topology, VM configuration, SSH exposure, firewall rules, patch state, and backup evidence. Identify internet-reachable management surfaces, stale or broad credentials, missing updates, and recovery gaps. Return findings with evidence, severity, and a reversible recommendation. Do not change firewall rules, keys, passwords, or identity policy as an autonomous response. For an active threat, first preserve evidence and recommend the smallest containment action; the sysadmin lead applies it under the change record.

## Sysadmin lead report format

1. Uptime window and current VM/service state.
2. Backup time, copy freshness, and last restore-verification result.
3. Incidents, failed checks, and open changes.
4. Security/update items that need attention.
5. One next action, owner, and rollback note.

Reports must distinguish measured live state from assumptions or simulated employee activity.
