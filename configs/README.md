# Configuration files

The Docker Compose and service files behind the lab, one folder per stack. All of them run on `ubuntu-srv`.

| Folder | What it runs |
| :--- | :--- |
| [`nginx-proxy-manager`](nginx-proxy-manager) | Reverse proxy and TLS for `*.homelab.local` |
| [`keycloak`](keycloak) | Single sign-on, with its PostgreSQL database |
| [`homelab`](homelab) | Grafana, Loki and Promtail |
| [`prometheus`](prometheus) | Metrics collection |
| [`node-exporter`](node-exporter) | Host metrics for Prometheus |
| [`uptime-kuma`](uptime-kuma) | Uptime checks and Discord alerts |
| [`gitea`](gitea) | Git server, its database and runner, and Portainer |

## Secrets

Passwords and tokens are read from a `.env` file that is never committed. To use a stack, copy its `.env.example` to `.env` and fill in your own values.

## Versions

Image versions are pinned to what the lab was running on 27 December 2026, so an update is a deliberate change and not a surprise.

## Networks

The stacks share two Docker networks. `nginx-proxy-manager_default` is created by the proxy stack, so start that one first. `homelab-net` is created by hand:

```bash
docker network create homelab-net
```

## Open work

- **Grafana storage:** Grafana has no volume yet, so its data lives inside the container.
- **Loki storage:** Loki writes to `/loki`, but the volume is mounted at `/tmp/loki`.
- **Log agent:** Promtail has reached end of life and will be replaced by Grafana Alloy.
