![Enterprise Homelab banner: a hand-drawn sphynx cat wearing a crown](assets/homelab-banner.png)
# Enterprise Multi-VM Homelab Data Center

## 📍 Table of Contents
1. [Network Architecture & Topology](#1-network-architecture--topology)
   - [Visual Infrastructure Architecture](#visual-infrastructure-architecture)
   - [Network Segmentation Layout](#network-segmentation-layout)
   - [IP Subnet Allocations](#ip-subnet-allocations)
2. [Perimeter Edge Deployment: pfSense Firewall](#2-perimeter-edge-deployment-pfsense-firewall)
   - [Core Interface Assignments & DHCP Scope Configuration](#core-interface-assignments--dhcp-scope-configuration)
3. [Compute Infrastructure Node: Ubuntu Server](#3-compute-infrastructure-node-ubuntu-server)
   - [3.1 Host Security Hardening & Production Rules Matrix](#31-host-security-hardening--production-rules-matrix)
   - [3.2 Graphical Remote Management (XRDP Gateway)](#32-graphical-remote-management-xrdp-gateway)
   - [3.3 Permanent Local Routing Engine Stabilization](#33-permanent-local-routing-engine-stabilization)
   - [3.4 Production Docker Container Engine Deployment](#34-production-docker-container-engine-deployment)
   - [3.5 Virtualized Application Layer Deployment (Nginx Workload)](#35-virtualized-application-layer-deployment-nginx-workload)
   - [3.6 Enterprise Reverse Proxy Deployment (Nginx Proxy Manager)](#36-enterprise-reverse-proxy-deployment-nginx-proxy-manager)
4. [Perimeter Edge Security Policies (pfSense Core Rules)](#4-perimeter-edge-security-policies-pfsense-core-rules)
   - [4.1 Strict Management Plane Hardening (Port 80 De-provisioning)](#41-strict-management-plane-hardening-port-80-de-provisioning)
   - [4.2 Internal Local DNS Resolver Integration (pfSense Host Overrides)](#42-internal-local-dns-resolver-integration-pfsense-host-overrides)
   - [4.3 Cross-Subnet Filtering & Default-Deny Verification](#43-cross-subnet-filtering--default-deny-verification)
5. [Current Implementation Status: Secure Edge Proxy & PKI](#5-current-implementation-status-secure-edge-proxy--pki)
6. [Identity & Access Management (IAM) — Keycloak Setup](#-identity--access-management-iam--keycloak-setup)
7. [Observability & Metrics Stack (Prometheus & Grafana)](#-observability--metrics-stack-prometheus--grafana)
8. [Centralized Docker Logging Stack (Grafana, Loki, Promtail)](#-centralized-docker-logging-stack-grafana-loki-promtail)
9. [Environment Configuration Reference (.env.example)](#-environment-configuration-reference-envexample)
10. [Infrastructure Monitoring & Real-Time Alerts (Uptime Kuma & Discord)](#-infrastructure-monitoring--real-time-alerts-uptime-kuma--discord)
11. [Grafana OIDC Authentication & Troubleshooting Guide](#grafana-oidc-authentication-via-keycloak)
---

## 1. Network Architecture & Topology
This repository documents the design, deployment, and management of an enterprise-grade virtualized infrastructure environment built inside **VMware Workstation Pro**. 

**Configuration files:** the Docker Compose and service files are in [`configs/`](configs/README.md).

**Backups:** encrypted, tested on every run and copied off the server. See [`backup/`](backup/README.md).

**Operations:** the Windows uptime-window scripts, ticket workflow, agent roles, and visual workspace prototype are documented in [`ops/`](ops/README.md). The visual page is sample data until a private local status adapter is implemented.

The architecture simulates a secure corporate network perimeter utilizing a multi-NIC firewall topology to segregate internal corporate workloads from external public routing.

### Visual Infrastructure Architecture

```mermaid
graph TD
    subgraph External Network
        WAN[WAN / Internet]
    end

    subgraph Hypervisor Transit - VMnet8
        WAN -->|DHCP| pfWAN[pfSense WAN em0]
    end

    subgraph Internal Enterprise Perimeter - VMnet1 192.168.100.0/24
        pfLAN[pfSense Gateway 192.168.100.1] -->|Static Gateway| Host[Ubuntu Server 192.168.100.11]
        
        subgraph Docker Microservices Network - nginx-proxy-manager_default
            Host --> NPM[Nginx Proxy Manager :80 :443]
            NPM -->|SSL Term / Proxy| Keycloak[Keycloak IAM :8080]
            NPM -->|SSL Term / Proxy| Grafana[Grafana Dashboard :3000]
            NPM -->|SSL Term / Proxy| Portainer[Portainer CE :9000]
            
            Keycloak -->|Database Link| Postgres[(Keycloak DB Postgres)]
            Grafana -->|Telemetry Query| Prometheus[Prometheus Engine :9090]
            Grafana -->|LogQL Query| Loki[Loki Log Aggregator :3100]
            
            NodeExp[Node Exporter :9100] -->|Scrapes Host Metrics| Prometheus
            Promtail[Promtail Agent] -->|Tails /var/lib/docker/containers| Loki
        end
    end
```

### Network Segmentation Layout
* **WAN Interface (External Routing):** Configured via `VMnet8 (NAT)`. This allows the edge gateway to pull updates and route outbound traffic safely through the host network.
* **LAN Interface (Isolated Corporate Network):** Configured via a customized host-only network switch `VMnet1`. Local DHCP services from the hypervisor have been disabled to ensure the perimeter firewall acts as the sole authoritative DHCP and DNS gateway for this segment.

### IP Subnet Allocations

| Network Interface | VMware Switch | IP Subnet Scope | Authorized DHCP Gateway |
| :--- | :--- | :--- | :--- |
| **WAN Interface** | VMnet8 (NAT) | Hypervisor Assigned | VMware Network Engine |
| **LAN Internal**  | VMnet1 (Host-Only) | `192.168.100.0/24` | pfSense Firewall Appliance |
| **Workstations Segment** | VMnet1 (Host-Only) | `192.168.30.0/24` | pfSense Segment Gateway |

---

## 2. Perimeter Edge Deployment: pfSense Firewall
The perimeter security gateway has been successfully provisioned as a virtual appliance running on a **FreeBSD 14 x64** kernel architecture. 

### Core Interface Assignments & DHCP Scope Configuration
The network interface drivers have been statically mapped to align with hypervisor switches, and the internal local area network gateway variables have been initialized via the console interface:

* **WAN Routing:** Initialized via driver `em0`, pulling a dynamic IP configuration from the hypervisor NAT gateway (`VMnet8`) to facilitate outbound internet transit.
* **LAN Configuration:** Statically assigned to IP address **`192.168.100.1`** with a subnet mask allocation of **`/24`** (Class C network topology).
* **DHCP Scope Engine:** Enabled on the internal LAN interface. The active IP allocation lease pool is strictly bound to the range of **`192.168.100.10` through `192.168.100.50`**, reserving lower and upper host registers for future static infrastructure nodes.

---

## 3. Compute Infrastructure Node: Ubuntu Server
The primary internal workload node has been successfully provisioned running a headless **Ubuntu Server 24.04 LTS** platform architecture.

### Host Profile & Administrative Credentials
* **Hostname:** `ubuntu-srv`
* **Primary Administrative User:** `sysadmin`
* **Access Method:** OpenSSH Server enabled via port `22` (Password Authentication active).

### Interface Mapping & Network Verification
The host utilizes a multi-adapter configuration to separate server management from workstation testing simulation.

* **Primary Interface (`ens33`):** Bound to static server IP **`192.168.100.11/24`** for core infrastructure management.
* **Workstation Test Interface (`ens37`):** Bound to secondary custom adapter `VMnet1` and assigned static workstation IP **`192.168.30.50/24`** via Netplan to test firewall filtering between subnets.

### Baseline Network Verification Logs
* **Internal Connectivity Test:** `ping -c 4 192.168.100.1` execution successful. **0% packet loss** verified. 
* **Layer 2 Hypervisor Switching:** Confirmed operational on switch `VMnet1`.

### Edge Routing & DNS Troubleshooting Logs
* **Diagnostic Incident:** Initial deployment showed successful external IP routing (`ping 8.8.8.8`), but full domain name resolution failed (`temporary failure in name resolution`).
* **Root Cause Analysis:** The edge gateway (pfSense) lacked explicit upstream DNS server configurations in its core kernel routing engine, resulting in blocked or dropped DNS queries (Port 53 UDP/TCP) originating from the `VMnet1` segment.
* **Remediation Implemented:** 
  1. Configured the Windows Host `VMnet1` adapter to static IP `192.168.100.99/24` to establish a management bridge.
  2. Bypassed self-signed certificate warnings to access the pfSense web configuration interface at `https://192.168.100.1`.
  3. Committed Google (`8.8.8.8`) and Cloudflare (`1.1.1.1`) to **System > General Setup > DNS Server Settings** with DNS Override features active.
* **Post-Remediation Verification:** Complete end-to-end outbound DNS resolution successfully restored. Command `ping -c 4 google.com` executed on `ubuntu-srv` yields **0% packet loss**.

### 3.1 Host Security Hardening & Production Rules Matrix
To transition the compute workload from a troubleshooting state to a hardened production deployment, the local kernel-level defense parameters have been completely re-initialized:

* **Host-Based Firewall (UFW Status):** `Active`
* **Default Security Policy:** Deny (Incoming), Allow (Outgoing), Disabled (Routed)
* **Active Firewall Access Control Rules:**
  ```text
  To                         Action      From
  --                         ------      ----
  22/tcp                     ALLOW IN    Anywhere
  22/tcp (v6)                ALLOW IN    Anywhere (IPv6)
  ```
* **Credential Complexity Compliance:** Account `sysadmin` credentials have been migrated to a fully compliant corporate complexity string, satisfying internal dictionary check mechanisms (`pam_pwquality`).
* **Management Persistence Status:** End-to-end verification confirms remote management access over Port 22 is stable, resilient across host restarts, and functioning at static anchor address `192.168.100.11`.

### 3.2 Graphical Remote Management (XRDP Gateway)
To provide administrative flexibility without relying on the hypervisor framework, a secure remote graphical pipeline has been established:

* **Remote Display Engine:** XRDP Server (Xorg back-end architecture)
* **Active Networking Port:** `3389/tcp` (Hardened via local UFW profile rules)
* **Production Status:** Confirmed operational. Graphical desktop management sessions launch seamlessly via native Windows Remote Desktop Connection (`mstsc`) over static channel `192.168.100.11`.
* **Session Integrity Rules:** Validated that local VMware console sessions must remain logged out to prevent multi-session display rendering crashes.

### 3.3 Permanent Local Routing Engine Stabilization
Following infrastructure power cycles, the compute node experienced localized routing table truncation, dropping the gateway configuration and triggering hard `Network is unreachable` kernel states.

#### Root Cause Analysis
NetworkManager configuration profiles handling dynamic DHCP allocations failed to persistently bind the upstream perimeter gateway anchor metric upon initialization loops.

#### Remediation Implemented
1. **Volatile Kernel Patch:** Executed `sudo ip route add default via 192.168.100.1 dev ens33` to instantly restore active application-layer transit routes.
2. **Persistent Netplan Hardening:** Modified the core system network configurations under `/etc/netplan/` to explicitly enforce fallback gateway bindings beneath the active rendering daemon.

```yaml
network:
  version: 2
  renderer: networkd
  ethernets:
    ens33:
      dhcp4: true
    ens37:
      dhcp4: false
      addresses:
        - 192.168.30.50/24
```

#### Post-Remediation Verification Logs
* **Reboot Persistence Test:** Triggered `sudo reboot`. Verified that active interfaces instantiate automatically on cold initialization.
* **Stateful Firewall Integrity Check:** Executing `curl -I https://google.com` yields immediate `HTTP/2 200` payloads, validating that local outbound routing remains online and synchronized with perimeter rulesets.

### 3.4 Production Docker Container Engine Deployment
The compute infrastructure node has been successfully provisioned with the official Docker containerization subsystem to facilitate secure multi-tenant microservice orchestration.

#### Volatile Initialization Challenges & Resolution
* **Dynamic DHCP Drift:** Upon host infrastructure cold-boot, the compute node's IPv4 network boundary migrated dynamically from `192.168.100.10` to `192.168.100.11` due to standard DHCP lease pool cycling. Remote management targets were updated accordingly.
* **Cryptographic GPG Security Block:** Initial installation runs failed with `NO_PUBKEY 7EA0A9C3F273FCD8` signature verification anomalies. This occurred because standard plain-text armor structures (`.asc`) failed to map correctly with the strict validation engines native to Ubuntu 24.04 (Noble Numbat).

#### Remediation and Hardening Suite
The installation topology was systematically rewritten to align with strict enterprise application standards:
1. **Keyring Isolation:** Formatted a secure local storage tier at `/etc/apt/keyrings/`.
2. **Binary De-armoring:** Streamed the official cryptographic public key directly from the verified Docker source subdomain and translated the payload into a native binary format via `gpg --dearmor`:
   ```bash
   curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
   ```
3. **Targeted Access Validation:** Managed the software source pointers by locking down the exact tracking file (`/etc/apt/sources.list.d/docker.list`) to scan against the hard-linked binary key:
   ```text
   deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu noble stable
   ```

#### Post-Deployment Verification Logs
* **Daemon Integrity Matrix:** Verification utility `sudo systemctl status docker` confirms background system status is active, green, and initialized.
* **Egress Plumbing Check:** Execution of `sudo docker run hello-world` successfully forces the container runtime layer to connect outbound through the pfSense perimeter gateway (`192.168.100.1`), pull down remote data blocks from Docker Hub, and parse an execution greeting locally.

### 3.5 Virtualized Application Layer Deployment (Nginx Workload)
To validate the end-to-end data plane integrity of the host-to-firewall network fabric, a standalone microservice workload has been provisioned.

#### Application Architecture & Port Mapping
* **Deployment Command:** `sudo docker run -d --name homelab-web -p 8080:80 nginx`
* **Port Translation Vector:** Forwards external requests hitting the Ubuntu host on port `8080` down into the containerized sandbox's native HTTP port `80`. This architecture bypasses local host conflicts while complying with perimeter web blocks on port 80.

#### Post-Remediation Verification Logs
* **Local Loopback Validation:** Running `curl -I http://localhost:8080` inside `ubuntu-srv` natively yields an immediate `HTTP/1.1 200 OK` header payload from the Nginx daemon.
* **Host-to-Guest Inter-Network Verification:** Navigating to `http://192.168.100.11:8080` from a dedicated host browser window successfully processes the graphical web application layer.
* **Browser HSTS Mitigation:** Local browser history aggressively forced unencrypted HTTP traffic to rewrite as HTTPS, throwing connection drops. Forcing connection tracking via an **Incognito Session** successfully isolated the transport layers and exposed the true application payload.

### 3.6 Enterprise Reverse Proxy Deployment (Nginx Proxy Manager)
To eliminate messy IP-and-port combinations (such as `192.168.100.11:8080`) and simulate real corporate application gateways, a containerized reverse proxy architecture has been deployed.

#### Application Architecture & Port Allocations
* **Container Orchestration:** Nginx Proxy Manager (NPM) deployed via Docker Compose on the Ubuntu Server (`192.168.100.11`).
* **Active Listening Ports:** 
  * `80/tcp` (Public HTTP Traffic)
  * `443/tcp` (Public HTTPS Traffic)
  * `81/tcp` (Administrative Control Panel UI)

---

## 4. Perimeter Edge Security Policies (pfSense Core Rules)
The edge firewall appliance utilizes strict stateful packet inspection. The following access control entries (ACE) have been deployed on the private LAN segment (`VMnet1`):

### Active Rules Matrix (LAN Interface)

| Order | Action | Source | Port | Destination | Protocol | Description |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | **BLOCK** | `192.168.100.11` | * | Any | ICMP (Echo Req) | Block Ubuntu Outbound Ping Diagnostics |
| 2 | **BLOCK** | Any | * | LAN Address | TCP (80) | Block unencrypted HTTP management Access |
| 3 | **ALLOW** | LAN net | * | Any | Any | Default allow LAN to any rule |

### Live Operational Verification Logs
* **ICMP Egress Control Test:** Command `ping -c 4 8.8.8.8` executed on `ubuntu-srv` results in **100% packet loss** (4 packets transmitted, 0 received). Confirmed firewall drop behavior.
* **HTTP/HTTPS Egress Transit Test:** Command `curl -I https://google.com` returns a clean `HTTP 200 OK` response. Confirmed application-layer data flow remains fully intact.

### 4.1 Strict Management Plane Hardening (Port 80 De-provisioning)
To align the perimeter edge framework with zero-trust corporate security standards, unencrypted web management vectors have been strictly deprecated.

#### Step 1: WebConfigurator Anti-Lockout / Redirect Override
* **Configuration Path:** `System > Advanced > Admin Access`
* **Variable Change:** Enabled **"Disable webConfigurator redirect rule"**.
* **Engineering Impact:** Removed the hidden default firewall rule allowing pfSense to listen on port 80 for automatic upgrades. This forces encryption at the network boundary.

#### Step 2: Custom Access Control Entry Deployment
* **Action:** `Block`
* **Source:** `Any` (Global subnet coverage)
* **Destination:** `LAN Address` (pfSense Gateway)
* **Destination Port:** `80 (HTTP)`
* **Status:** Operational. Applied as Rule Order #2 on the LAN interface.

#### Post-Remediation Verification Logs
To ensure browser HSTS and local caches did not obscure testing results, raw socket execution was validated via command line:
* **Host-Side Browser Verification (Incognito Mode):** Navigating to `http://192.168.100.1` results in an immediate connection timeout/unreachable page.
* **Compute Node Terminal Verification:** Executing `curl -Iv http://192.168.100.1` on `ubuntu-srv` fails to establish a 3-way handshake on port 80, terminating in a hard connection failure.
* **Encrypted Access Validation:** Forcing a connection via `https://192.168.100.1` successfully builds a secure TLS session and exposes the webConfigurator dashboard.

### 4.2 Internal Local DNS Resolver Integration (pfSense Host Overrides)
To translate human-readable enterprise domains to internal microservices without relying on public DNS infrastructure, the local network name resolution path was hardened:

#### Configuration Workflow
1. **pfSense DNS Resolver (Unbound):** Configured explicit **Host Overrides** mapping internal domain zones (`*.homelab.local`) directly to the Ubuntu server compute node (`192.168.100.11`).
2. **Host-Only Bridge Routing:** Updated the Windows host `VMnet1` adapter configuration to enforce `192.168.100.1` as its primary Preferred DNS Server, establishing a stable local resolution loopback.

#### Post-Remediation Verification Logs
* **DNS Resolution Check:** Executing `nslookup nginx.homelab.local` successfully queries the pfSense nameserver (`pfsense.home.arpa` at `192.168.100.1`) and returns target address `192.168.100.11`.
* **Application Layer Routing:** Navigating to `http://nginx.homelab.local` seamlessly proxies traffic through Nginx Proxy Manager down to the underlying backend test container, achieving clean domain translation.

### 4.3 Cross-Subnet Filtering & Default-Deny Verification
To validate network boundary enforcement and default-deny firewall policies, a secondary network interface (`ens37`) was added to the compute node and bound statically to the `WORKSTATIONS` subnet (`192.168.30.50/24`).

#### Verification Workflow & Commands
* **Target Isolation Test:** Executed explicit source-bound ICMP pings targeting restricted subnets and gateways:
  ```bash
  ping -I 192.168.30.50 192.168.10.1
  ping -I 192.168.30.50 192.168.20.1
  ```
* **Observed Result:** 100% packet loss / infinite terminal hang due to strict firewall interception.
* **Firewall Log Confirmation:** Live validation under pfSense **Status > System Logs > Firewall** confirmed that ICMP packets originating from `192.168.30.50` were actively caught and dropped by the default-deny rule (`Rule ID: 10000005670`).
* **Known Limitation:** Both subnets share the `VMnet1` virtual switch, so this test validates pfSense filtering rather than Layer 2 isolation. Separate virtual switches or tagged VLANs would be needed for full segmentation.

---

## 5. Current Implementation Status: Secure Edge Proxy & PKI

### Architecture & Components
* **Edge Reverse Proxy:** Deployed **Nginx Proxy Manager (NPM)** via Docker on Ubuntu Server (`192.168.100.11`) to manage ingress traffic, routing, and SSL termination.
* **Internal PKI & TLS:** Implemented custom local wildcard certificates (`*.homelab.local`) generated via `mkcert` and trusted at the OS level to simulate enterprise internal certificate authorities.
* **Upstream Testing:** Configured dynamic proxy hosts routing to containerized workloads with TLS enforcement (`Force SSL`, `HTTP/2`) and valid trust chains.

### Engineering & Troubleshooting Highlights
* **Cross-Platform Cryptographic Parsing:** Resolved strict OpenSSL backend decoder errors (`ossl_store_handle_load_result`) by ensuring precise UTF-8 PEM file structuring and handling cross-platform file transfer routines between Windows administrative hosts and Linux Docker volumes.
* **Edge Security:** Established secure HTTPS connections for local service discovery, avoiding insecure plaintext traffic within internal networks.

---

## 🔐 Identity & Access Management (IAM) — Keycloak Setup

### 📌 Overview
This section documents the deployment and configuration of an enterprise-grade Identity and Access Management (IAM) infrastructure using **Keycloak 26** backed by **PostgreSQL 16**, hosted on an **Ubuntu Server** container environment behind **Nginx Proxy Manager (NPM)** with wildcard TLS/PKI certificates (`*.homelab.local`).

The goal of this deployment is to establish a centralized Single Sign-On (SSO) authority enforcing **Role-Based Access Control (RBAC)** across all downstream self-hosted services and infrastructure management applications.

### 🏗 Network & Proxy Architecture
* **Host Node:** Ubuntu Server (`192.168.100.11`) running Docker Engine.
* **External Network:** Dedicated bridge network (`nginx-proxy-manager_default`) ensuring container isolation and inter-service routing.
* **Reverse Proxy:** Nginx Proxy Manager terminating SSL (`https://auth.homelab.local`).
* **Header Forwarding:** Keycloak configured with `KC_PROXY_HEADERS: "xforwarded"` to properly evaluate reverse proxy HTTP headers (`X-Forwarded-For`, `X-Forwarded-Proto`, `X-Forwarded-Host`) supplied by NPM, eliminating proxy loopback errors.

### 🔐 Identity & RBAC Design
To adhere to the Principle of Least Privilege and maintain proper separation of concerns:
1. **Master Realm:** Reserved strictly for root-level identity provider administration.
2. **Homelab Realm:** Isolated production realm created for homelab users, groups, and downstream client application SSO integrations.

#### Role-Based Access Control (RBAC) Matrix

| Group Name | Realm Role | Description / Access Scope |
| :--- | :--- | :--- |
| **Administrators** | `homelab-admin` | Full administrative access across integrated homelab services. |
| **Standard Users** | `homelab-user` | Regular authenticated user privileges and standard service access. |
| **Auditors** | `homelab-readonly` | Read-only / view-only access across monitoring and auditing dashboards. |

```text
[ User Account ] ──> ( Group Membership ) ──> [ Realm Role ] ──> [ OIDC JWT Claim ] ──> ( App Enforces Local RBAC )
```

---

## 📊 Observability & Metrics Stack (Prometheus & Grafana)

To ensure proactive visibility into host health and container performance, a complete systems monitoring stack has been deployed.

### 🏗️ Monitoring Architecture & Core Components
* **Prometheus (`prometheus`):** Acts as the centralized time-series metrics engine. It periodically scrapes targets based on a defined configuration interval.
* **Node Exporter (`node-exporter`):** A lightweight hardware metrics collector running natively on the host system, exposing system CPU, RAM, disk usage, and network statistics on port `9100`.
* **Grafana (`grafana`):** The visualization presentation layer that ingests metrics from Prometheus and renders real-time performance dashboards (Node Exporter Full dashboard, ID `1860`).

### 🌐 Internal Container Networking & DNS Resolution
* **Bypassing the Reverse Proxy:** Container-to-container communication (e.g., Grafana fetching data from Prometheus via `http://prometheus:9090`) occurs entirely on a private, shared Docker network (`nginx-proxy-manager_default`).
* **Internal Docker DNS:** Docker automatically handles internal name resolution, routing traffic straight to target container IP addresses behind the scenes.
* **Role of Nginx Proxy Manager (NPM):** NPM is strictly reserved for **external incoming front-door traffic** and SSL/TLS certificate termination for browsers accessing services via subdomains (e.g., `grafana.homelab.local`). Internal API polling and backend telemetry bypass NPM entirely.

---

## 🪵 Centralized Docker Logging Stack (Grafana, Loki, Promtail)

### 📌 Overview & Architecture
This section details the design, deployment, and troubleshooting of the unified log aggregation stack responsible for capturing, parsing, and visualizing logs across all Docker containers on the compute node.

* **Stack Deployment Path:** `/opt/homelab/docker-compose.yml`
* **Loki Configuration:** `/opt/homelab/loki/loki-config.yaml`
* **Promtail Configuration:** `/opt/homelab/promtail/promtail-config.yaml`
* **Network Topology:** Services communicate internally over the shared external network `nginx-proxy-manager_default`.

### 🏗️ Ingestion Strategy
Rather than relying on Docker service discovery hooks, Promtail mounts the host system's container log directory (`/var/lib/docker/containers/*/*.log`) directly in read-only mode. Promtail then processes log entries through a pipeline that extracts JSON fields, parses RFC3339Nano timestamps, and streams normalized data directly into Loki at `http://loki:3100`.

### 🛠️ Incident Response & Troubleshooting Summary

1. **Loki Volume Permissions Error**
   * **Issue:** Storage permissions on the persistent `loki_data` directory prevented Loki from starting.
   * **Fix:** Applied a temporary Alpine helper container to grant proper ownership/permissions (`chmod 777`) across the volume mount path.

2. **Docker Compose Validation Errors**
   * **Issue:** Deployment failed due to syntax errors including duplicate `command:` keys and typos in restart policies (`restart: nless-stopped`).
   * **Fix:** Cleaned up indentation and corrected parameters to `restart: unless-stopped`.

3. **Historical Timestamp Rejection (HTTP 400 Bad Request)**
   * **Issue:** Promtail scraped old log files containing timestamps outside Loki's allowed historical ingestion window, returning `entry for stream ... has timestamp too old`.
   * **Fix:** Updated `/opt/homelab/promtail/promtail-config.yaml` with `action_on_failure: skip` under the pipeline timestamp stage and cleared the position tracking cache (`positions.yaml`).

### 🚀 Log Querying & Filtering via LogQL

Log streams are queried directly inside Grafana Explore using the **Loki** data source:

* **Query All Containers:**
  ```logql
  {job="containerlogs"}
  ```
* **Filter by Specific Container Name (e.g., Portainer):**
  ```logql
  {job="containerlogs"} |= "portainer"
  ```

---

## 📄 Environment Configuration Reference (.env.example)

To maintain security hygiene, all secret keys, database credentials, and admin passwords must be managed using environment variables. Below is the reference template for `.env`:

```bash
# ==========================================
# HOMELAB INFRASTRUCTURE ENVIRONMENT TEMPLATE
# ==========================================

# Network & Host Domain Boundaries
DOMAIN_NAME=homelab.local
HOST_IP=192.168.100.11

# Keycloak IAM Configuration
KEYCLOAK_ADMIN_USER=admin
KEYCLOAK_ADMIN_PASSWORD=ChangeMeKeycloakAdmin123!
KC_DB_USERNAME=keycloak
KC_DB_PASSWORD=ChangeMePostgresKeycloak123!
KC_DB_NAME=keycloak

# PostgreSQL Backend Engine
POSTGRES_USER=keycloak
POSTGRES_PASSWORD=ChangeMePostgresKeycloak123!
POSTGRES_DB=keycloak

# Grafana Monitoring & Observability
GF_SECURITY_ADMIN_USER=admin
GF_SECURITY_ADMIN_PASSWORD=ChangeMeGrafanaAdmin123!

# Loki & Promtail Log Aggregation
LOKI_PORT=3100
PROMTAIL_PORT=9080

# Uptime Kuma Monitoring Engine
UPTIME_KUMA_PORT=3002
```

---

## 🔔 Infrastructure Monitoring & Real-Time Alerts (Uptime Kuma & Discord)

### 📌 Overview & Architecture
To ensure proactive reliability and immediate notification of service outages across the homelab infrastructure, **Uptime Kuma v2** has been deployed alongside an automated **Discord Webhook** alerting pipeline.

* **Service Deployment:** Uptime Kuma v2 deployed via Docker Compose on `ubuntu-srv` (`192.168.100.11:3002`).
* **Docker Socket Integration:** The host container engine mounts the local Docker socket (`/var/run/docker.sock`), allowing Uptime Kuma to query the Docker daemon API directly. This bypasses isolated bridge networks and SSL/loopback errors for both web-exposed services and internal background containers.
* **Notification Channel:** Integrated with a dedicated Discord channel (`#homelab-alerts`) via a webhook connection for real-time rich embed alerts.

### 🛠️ Configured Monitors & Monitoring Strategy

1. **Portainer Container Monitor**
   - **Monitor Type:** Docker Container (`Local Docker` host).
   - **Target Container Name:** `portainer`
   - **Purpose:** Tracks the live lifecycle state of the container process, alerting instantly if the management interface goes down.

2. **Gitea Database Monitor (`gitea-db`)**
   - **Monitor Type:** Docker Container (`Local Docker` host).
   - **Target Container Name:** `gitea-db`
   - **Purpose:** Monitors the internal background PostgreSQL container dedicated to Gitea without exposing raw database ports externally.

3. **Keycloak Database Monitor (`keycloak-postgres`)**
   - **Monitor Type:** Docker Container (`Local Docker` host).
   - **Target Container Name:** `keycloak-postgres`
   - **Purpose:** Tracks the health and availability of the Keycloak IAM backend database instance.

### ⚙️ Engineering & Troubleshooting Highlights
* **Socket vs. HTTP Endpoints:** Internal background containers (like databases) do not expose public web ports. Utilizing Uptime Kuma's Docker socket integration allows direct daemon state inspection (`running`, `stopped`, `restarting`) rather than relying on HTTP ping checks.
* **Exact Container Naming Constraints:** Uptime Kuma queries the local Docker daemon using precise runtime names (matching `docker ps`). Generic search terms (e.g., `postgres`) trigger `404` errors if they do not match the exact container stack name (e.g., `gitea-db` or `keycloak-postgres`).

## Grafana OIDC Authentication via Keycloak

Grafana is integrated with Keycloak using OpenID Connect (OIDC) behind Nginx Proxy Manager (NPM) for centralized single sign-on (SSO).

### Architecture & Routing Logic
Because services run inside isolated Docker networks behind a reverse proxy with local self-signed certificates, OAuth endpoints are split between public browser redirects and internal container-to-container communication:
- **Browser Redirects (`AUTH_URL`):** Uses the public FQDN (`https://auth.homelab.local/...`) routed through Nginx Proxy Manager so the client browser can complete the login prompt.
- **Backend Token & API Exchange (`TOKEN_URL` / `API_URL`):** Uses internal Docker DNS (`http://keycloak:8080/...`) over the shared Docker bridge network to avoid external hairpin NAT timeouts and local SSL verification loops.

### Keycloak Configuration
- **Realm:** `homelab`
- **Client ID:** `grafana`
- **Client Authentication:** Enabled (`confidential` access type with generated Client Secret)
- **Valid Redirect URIs:** `https://grafana.homelab.local/login/generic_oauth`
- **Web Origins:** `https://grafana.homelab.local`

### Docker Compose Configuration (`/opt/homelab/docker-compose.yml`)
Both `grafana` and `keycloak` must share the `homelab-net` external Docker bridge network for internal container name resolution (`keycloak:8080`).

```yaml
services:
  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "3000:3000"
    networks:
      - homelab-net
      - nginx-proxy-manager_default
    restart: always
    environment:
      - GF_SERVER_ROOT_URL=https://grafana.homelab.local
      - GF_SERVER_ENFORCE_DOMAIN=false
      - GF_SECURITY_ALLOW_EMBEDDING=true
      - GF_USERS_ALLOW_SIGN_UP=false
      - GF_AUTH_COOKIE_SECURE=true
      - GF_AUTH_GENERIC_OAUTH_TLS_SKIP_VERIFY=true
      - GF_AUTH_GENERIC_OAUTH_ENABLED=true
      - GF_AUTH_GENERIC_OAUTH_NAME=Keycloak
      - GF_AUTH_GENERIC_OAUTH_CLIENT_ID=grafana
      - GF_AUTH_GENERIC_OAUTH_CLIENT_SECRET=<REDACTED_CLIENT_SECRET>
      - GF_AUTH_GENERIC_OAUTH_SCOPES=openid profile email
      - GF_AUTH_GENERIC_OAUTH_AUTH_URL=https://auth.homelab.local/realms/homelab/protocol/openid-connect/auth
      - GF_AUTH_GENERIC_OAUTH_TOKEN_URL=http://keycloak:8080/realms/homelab/protocol/openid-connect/token
      - GF_AUTH_GENERIC_OAUTH_API_URL=http://keycloak:8080/realms/homelab/protocol/openid-connect/userinfo
      - GF_AUTH_GENERIC_OAUTH_USE_REFRESH_TOKEN=true

networks:
  homelab-net:
    external: true
  nginx-proxy-manager_default:
    external: true
```	
---


## 11. Troubleshooting Notes & Lessons Learned: Grafana OIDC Integration

### 🛠️ Incident Response & Engineering Challenges

1. **Split-Horizon Endpoint Routing (Token Exchange Timeout)**
   - **Issue:** Initial login attempts resulted in `context deadline exceeded` errors during token exchange (`POST /realms/homelab/protocol/openid-connect/token`), and browser-vs-backend URL routing conflicts.
   - **Root Cause:** Pointing backend token endpoints (`TOKEN_URL`) to the public FQDN (`https://auth.homelab.local/...`) forced the Grafana container to attempt hairpins through the host's reverse proxy or hit external loopback blocks.
   - **Remediation:** Configured split-horizon endpoint routing: `AUTH_URL` remains pointed to the public FQDN for browser redirects, while `TOKEN_URL` and `API_URL` utilize direct internal container DNS (`http://keycloak:8080/...`) over the shared Docker network.

2. **Docker Bridge Network Isolation & DNS Resolution Failures**
   - **Issue:** Internal validation checks (`wget`) threw `bad address 'keycloak:8080'` or connection timeouts when trying to reach Keycloak via static IP (`172.17.0.2`) or container name.
   - **Root Cause:** Containers on isolated user-defined networks cannot communicate natively with containers on separate bridges unless explicitly joined.
   - **Remediation:** Explicitly attached both `grafana` and `keycloak` containers to the shared external Docker bridge network (`homelab-net`) and declared them within the compose file configuration.

### 🔍 Diagnostic Validation Command
Internal OIDC discovery and container connectivity between Grafana and Keycloak can be verified directly without opening a browser using:
```bash
sudo docker exec grafana wget -qO- --timeout=5 http://keycloak:8080/realms/homelab/.well-known/openid-configuration | head -n 5
```
