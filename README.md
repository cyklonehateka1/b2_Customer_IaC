# B2 Shopping – DevOps

Infrastructure and deployment for B2 Shopping (customer, vendor, admin). One Contabo VPS at launch; GCP cold standby for DR.

## Repo layout

```
b2_devops/
├── README.md
├── customer/terraform/contabo/
│   └── image/
├── customer/terraform/gcp/
└── customer/terraform/cloudflare/
```

---

## 3-day deployment plan

**Day 1:** Terraform/VPS, PostgreSQL, object storage (R2/Spaces/B2), backup script + cron, container registry, Docker Compose on VPS.  
**Day 2:** Backend on VPS, Redis, Cloudflare (DNS, CDN, WAF, TLS), API gateway (Nginx or Workers), frontends to object storage + CDN, end-to-end tests.  
**Day 3:** UFW, Fail2Ban, SSH key-only, secrets review, Prometheus + Grafana (or UptimeRobot), CI/CD skeleton, runbooks, DR procedure + GCP Terraform skeleton, load test, production checklist.

**Skip for now:** Kubernetes, read replicas, advanced queues, multi-region, full observability, automated DR. Use Docker Compose, single DB, Redis, basic monitoring.

**Commands:** `terraform init && terraform apply` (Contabo); `docker compose up -d`; backup: `pg_dump -h localhost -U postgres b2_shopping > backup.sql`; restore: `psql -h localhost -U postgres b2_shopping < backup.sql`. Cloudflare: A record → VPS IP; SSL Full/Strict; cache Standard or Aggressive.

---

## Blueprint summary

**Principles:** Data integrity non-negotiable; compute disposable; infra reproducible; downtime acceptable, data loss not; scale horizontally; cost-efficient.

**Providers:** Contabo VPS (primary); GCP cold standby (IaC, provision on disaster/drill); Cloudflare (DNS, CDN, TLS, WAF, traffic cutover).

**App:** React (customer/vendor/admin) as static builds → object storage + CDN. NestJS APIs + workers in Docker; stateless. PostgreSQL + Redis; S3-compatible storage. Single API gateway (routing, auth, rate limit).

**Phases:** 1) 1 VPS, Docker Compose (100–1k). 2) 2–3 VPS: 2× API, 1× DB (10k). 3) k3s + dedicated DB/Redis (100k). 4) Larger K8s + replicas (1M).

**DR:** GCP Terraform ready; provision on event; restore DB from WAL/backups; switch DNS to GCP.

---

## VPS specs by phase

| Phase   | Users   | VPS count | Notes |
|---------|---------|-----------|--------|
| 1       | 100–1k  | 1         | 6 vCPU, 16 GB, 200 GB SSD. All services on one box. |
| 2       | 10k     | 2–3       | 2× API (16 GB, 6 vCPU each), 1× DB (32 GB, 6–8 vCPU, 500 GB). Optional: Redis + monitoring VPS. |
| 3       | 100k    | 4–6       | k3s (1 master, 2–3 workers), dedicated DB (+ optional replica), Redis/monitoring. |
| 4       | 1M      | 8–12+     | Larger K8s, DB replicas, dedicated Redis, monitoring. |

Phase 1 single VPS: PostgreSQL 4–6 GB, API 2–3 GB, workers 1–2 GB, Redis 1–2 GB, Nginx 0.5 GB, Prometheus 1 GB, Grafana 0.5 GB.

---

## Surge to 10k users

**Detection:** Active users >5k/day, concurrent >500; API p95 >500ms, errors >1%; DB pool exhausted; CPU >80%, RAM >85%. Alerts: CPU/RAM >80%/85% for 5+ min, latency p95 >500ms, error rate >1%.

**Immediate (0–2 h):** Vertical scale (more RAM/vCPU if possible); tune DB pool, Redis, PostgreSQL; aggressive caching; Cloudflare + app rate limiting; add indexes, PgBouncer (50–100 conn, transaction pooling).

**Short-term (2–24 h):** Second VPS for API; load balance (Cloudflare or Nginx); optionally move DB to dedicated VPS (pg_dump/restore or replication).

**Phase 2 target:** 2× API VPS (16 GB, 6 vCPU), 1× DB VPS (32 GB, 6–8 vCPU, 500 GB), PgBouncer `b2_shopping = host=... port=5432 dbname=b2_shopping`, Nginx upstream least_conn to both API servers.

---

## Quick reference

| Task        | Command / note |
|------------|------------------|
| Contabo VPS | `customer/terraform/contabo/` – see README there. `vps_host`, `ssh_private_key_path` in `terraform.tfvars`. |
| Snapshot    | `customer/terraform/contabo/image/` – Contabo API + instance_id in tfvars. |
| DB backup   | `pg_dump -h localhost -U postgres b2_shopping \| gzip > backup.sql.gz` |
| DB restore  | `psql -h localhost -U postgres b2_shopping < backup.sql` |
