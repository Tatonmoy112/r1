# Edge Agent Appliance

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [hardware-lab](../hardware-lab.md), [offline-sync-protocol](../sync/offline-sync-protocol.md), [edge-agent AsyncAPI](../sync/edge-agent.asyncapi.yaml), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [security-architecture](../../07-architecture/security-architecture.md), [screen-flows](../ux/screen-flows.md), [edge-agent-replacement](runbooks/edge-agent-replacement.md)

The appliance runs the edge agent (ADR-007) on the branch LAN. It is a **managed appliance**: restaurant staff never log in to its operating system.

## 1. Hardware class

| Item | Minimum | Notes |
|---|---|---|
| Form factor | Fanless mini-PC, x86-64 (Intel N100 class) | Kitchen-adjacent heat and dust; no moving parts |
| CPU / RAM | 4 cores / 8 GB | The agent needs < 1 GB; the margin is for SQLite cache and updates |
| Storage | 128 GB SSD (NVMe or SATA) | Holds the A/B install slots, SQLite, the print spool and the local backup partition |
| Network | 1–2 × GbE (wired to the branch router) | Wi-Fi is disabled |
| Security | **TPM 2.0** | For disk-key sealing (§3) |
| Power | UPS-backed (≥ 60 min with the router, switch and printers) | Auto power-on after AC loss set in BIOS |

The validated bill of materials, test procedures (E1–E7) and the supported-hardware list are in [hardware-lab](../hardware-lab.md). One pre-imaged spare is kept per region of operation (in the pilot, one per pilot branch).

## 2. Operating system image

**Base.** Ubuntu Server LTS (the current LTS at Phase 3 start), minimal install. The image is built in CI (Packer or `ubuntu-image`), versioned, and signed. It contains:
- the OS hardening below;
- the agent runtime (Node SEA binary);
- systemd units;
- the **pinned public** release-signing keys (current and next);
- the first-boot provisioning service.

**It contains no secrets and no branch-specific data.**

| Hardening item | Setting |
|---|---|
| Accounts | No password login. A single `support` user with SSH keys only, SSH **disabled by default** and enabled per support session from the cloud (time-boxed, audited). Root login disabled. |
| Network | nftables default-deny inbound. Allowed: TCP 443 from the LAN (agent WSS/HTTPS), DHCP client, mDNS off. Outbound limited to 443 (cloud, ACME is cloud-side), NTP, DNS, and 9100 to printer IPs. |
| Services | Only the agent, its updater, chrony, journald and the unattended security updater for OS packages (Ubuntu security pocket, reboot only in the maintenance window) |
| Boot | UEFI Secure Boot on; BIOS password set; boot from USB disabled after provisioning |
| Filesystem | `/` mounted read-mostly (agent writes only under `/var/lib/r1-agent`); `noexec` on data mounts |
| Agent process | Dedicated system user; systemd sandboxing (`ProtectSystem=strict`, `NoNewPrivileges`, `PrivateTmp`, capability bounding with only `CAP_NET_BIND_SERVICE`) |
| Time | chrony against the cloud NTP pool + LAN router; skew > 2 min raises an alert (sync §11) |
| Logs | journald, persistent and size-capped (500 MB) |

## 3. Disk encryption decision

**Decision: full-disk encryption with LUKS2, key sealed to the TPM 2.0 (PCR 7, Secure Boot state), unlocked automatically at boot.**
- **Why.** The appliance holds the branch's open orders, staff PIN verifiers, its device token and its TLS private key. A stolen appliance must not expose them. Automatic unlock is needed because no one at the branch can type a passphrase after a power cut.
- **Accepted risk.** An attacker with the whole running box could still attack it. This is mitigated by revoking the device and its certificate remotely ([edge-agent-replacement](runbooks/edge-agent-replacement.md)), short-lived device tokens and certificate revocation.
- **Recovery key.** It is generated at provisioning and escrowed **only in the platform's Secrets Manager** under the device ID. It is never printed or stored at the branch.

## 4. Keys and certificate (NFR-SEC-007, NFR-SEC-008)

- At first boot the agent creates its **device key pair** and its **TLS key pair** on the device, in files readable only by the agent user, on the encrypted disk. The private keys **never leave the appliance** and are never in the image, the cloud or a backup.
- The TLS certificate for `<agent-id>.edge.<platform-domain>` is publicly trusted. The cloud obtains it through ACME DNS-01: the A record and TXT challenge go into the Route 53 `edge.` zone, using the agent's CSR ([offline-sync-protocol §9.4](../sync/offline-sync-protocol.md)).
- The certificate renews when fewer than 30 days remain; there is an alert at 14 days (AL-24).
- The agent serves only HTTPS and WSS. Plain HTTP is refused (hardware-lab E2).

## 5. Provisioning and pairing

```mermaid
sequenceDiagram
  autonumber
  participant F as Image build (CI)
  participant T as Technician
  participant A as Appliance
  participant C as Cloud
  participant M as Manager (admin app)
  F->>T: signed image + checksum
  T->>A: flash image (USB), enable Secure Boot, set BIOS password
  A->>A: first boot: LUKS + TPM seal, generate device and TLS keys
  M->>C: create EDGE_AGENT device slot, issue pairing code (org_issuePairingCode)
  T->>A: enter pairing code on the SCR-EDG-003 page (LAN, one-time)
  A->>C: org_pairDevice with device public key, receive device token
  A->>C: syn_requestAgentCertificate, syn_reportAgentTelemetry (LAN IP)
  C-->>A: certificate ready, then syn_getAgentCertificate
  A->>C: syn_getSnapshot (all streams)
  A-->>M: agent shown ONLINE in admin, devices can pair to it
```

- The **pairing code** is short-lived (15 min) and single-use. Before pairing, the status page shows only the pairing form and the hardware checks.
- Run the site-survey checks before go-live: DNS rebinding (R-504), LAN IP reservation for the agent, printer reachability (`intg_testPrint`), UPS run-time.

## 6. Signed updates and staged rollout

```mermaid
flowchart LR
  tag["tag agent-v semver"] --> build["build SEA bundle, SBOM"] --> sign["sign with agent-release KMS key"]
  sign --> up["upload to agent-releases bucket, register release as DRAFT"]
  up --> can["CANARY: lab appliances + 1 internal branch, 24 h"]
  can -->|"0 failures, health OK"| pil["PILOT: pilot branches, staged 25 % / 100 %, 72 h"]
  pil -->|"failure rate below 2 %"| sta["STABLE: all branches"]
  can -->|"failure"| halt["halt + investigate"]
  pil -->|"failure"| halt
```

- **Promotion.** Each stage is promoted by a person through the platform admin console (an audited action). It is never automatic.
- **Agent-side rules.** These are in [offline-sync-protocol §9.5](../sync/offline-sync-protocol.md): signature check against the pinned key, install only with empty queue and spool outside peak hours, A/B slots with a 60 s health check and automatic rollback.
- **Branch hold.** A branch can be held on its current version, for example during a promotion week. The hold is a branch configuration that suppresses offers; it is not a separate channel. The baseline wording ("stable/beta/pinned" in deployment §7) maps to STABLE / CANARY+PILOT / hold (CR candidate 2 in the [infra README](README.md)).
- **Compatibility.** The cloud supports agent N-1 for at least 30 days and returns `426 UPGRADE_REQUIRED` below `MIN_AGENT_VERSION` (NFR-UPG-002).
- **OS image updates** follow the same stages, as a full image for re-provisioning spares and as unattended security updates for running units.

## 7. Spare swap

- The pre-imaged spare is stored at the branch (or the nearest hub) **unpaired**, sealed, and labelled with its image version.
- The swap procedure is [edge-agent-replacement](runbooks/edge-agent-replacement.md):
  1. revoke the old agent (`org_revokeDevice`);
  2. pair the spare;
  3. resync from cloud snapshots;
  4. devices re-point automatically through configuration.
- Commands still on the failed unit are recovered from device outboxes ([offline-sync-protocol §9.6](../sync/offline-sync-protocol.md)).
- Target time: ≤ 30 min (hardware-lab E6).
- A failed unit is wiped (`org_confirmWipe` records the wipe) or destroyed. It is never re-used without re-imaging.

## 8. Local status page (SCR-EDG)

The agent serves a read-only status page at `https://<agent-id>.edge.<platform-domain>/status`, for users on the LAN with a manager PIN:
- SCR-EDG-001: mode, cloud reachability, queue depths, last sync, certificate expiry, disk, version.
- SCR-EDG-002: print spooler (jobs, retries, test print).
- SCR-EDG-003: pairing and update state.

Its wireframes are in [ux/wireframes/edg.md](../ux/wireframes/edg.md). It shows no customer data and offers no OS controls.

## 9. Logs and metrics shipping

| Data | Path | Limits |
|---|---|---|
| Metrics (`sync_*`, `print_*`, `agent_mode`, `lease_numbers_remaining`, disk, CPU, clock skew) | Batched every 60 s via `syn_reportAgentTelemetry` over WSS; buffered while offline | Buffer max 24 h of points, downsampled to 5 min after 1 h |
| Logs (agent JSON, same redaction rules as the cloud) | Batched upload to the cloud log pipeline when ONLINE | Local journal 500 MB cap; upload of WARN+ always, INFO sampled |
| Crash reports | Sentry (server SDK), scrubbed | Release tagged with the agent version |

The cloud attaches `tenant_id`, `branch_id` and `device_id` from the authenticated device token, never from the payload ([observability](observability.md)).
