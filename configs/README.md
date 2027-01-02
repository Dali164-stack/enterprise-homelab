# Configuration files

The Docker Compose and service files behind the lab, one folder per stack. All of them run on `ubuntu-srv`.

| Folder | What it runs |
| :--- | :--- |
| [`nginx-proxy-manager`](nginx-proxy-manager) | Reverse proxy and TLS for `*.homelab.local` |
| [`keycloak`](keycloak) | Single sign-on, with its PostgreSQL database |
| [`homelab`](homelab) | Grafana, Loki and Promtail |
| [`prometheus`](prometheus) | Metrics collection |
| [`node-exporter`](node-exporter) | Host metrics for Prometheus |
| [`uptime-kuma`](uptime-kuma) | Uptime checks, Discord, and private ntfy alerts |
| [`ntfy`](ntfy) | Private authenticated push notifications over Tailscale |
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

## Grafana setup as code

Grafana loads its data sources and the Node Exporter Full dashboard from files in [`homelab/grafana`](homelab/grafana), so they come back even if the container is rebuilt.

## Fixed

- **Grafana and Loki storage, 27 December 2026:** Grafana had no volume, and Loki's volume was mounted at `/tmp/loki` while it wrote to `/loki`. Recreating Grafana had already emptied it. The dashboard and data sources were recovered from an older volume, both services moved to permanent volumes, and Grafana was rebuilt on purpose to prove the data survives.

## Open work

- **Log agent:** Promtail has reached end of life and will be replaced by Grafana Alloy.
