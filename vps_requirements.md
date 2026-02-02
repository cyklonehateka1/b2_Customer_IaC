# VPS Requirements Based on Blueprint
## B2 Shopping Platform Infrastructure Specifications

---

## Overview

Based on the production blueprint, VPS requirements vary by scaling phase. This document outlines the number of VPS instances and specifications needed at each phase.

---

## Phase 1: 100-1k Users (Initial Launch)
**Timeline: Day 1-3 Deployment**

### VPS Count: **1 VPS**

All services run on a single VPS using Docker Compose.

### VPS Specifications:

**Recommended:**
- **CPU:** 4-6 vCPU cores
- **RAM:** 8-16 GB
- **Storage:** 100-200 GB SSD
- **Network:** 1 Gbps
- **Cost:** ~$15-30/month (Contabo pricing)

**Minimum (if budget constrained):**
- **CPU:** 2-4 vCPU cores
- **RAM:** 4-8 GB
- **Storage:** 80-100 GB SSD
- **Network:** 1 Gbps
- **Cost:** ~$10-15/month

### Services Running on This VPS:

1. **Backend API Services** (NestJS)
   - Customer API
   - Vendor API
   - Admin API
   - Shared services
   - **Resource:** ~2-4 GB RAM, 1-2 CPU cores

2. **Background Workers** (NestJS)
   - Email jobs
   - Image processing
   - Scheduled tasks
   - **Resource:** ~1-2 GB RAM, 0.5-1 CPU core

3. **PostgreSQL Database**
   - Primary database instance
   - **Resource:** ~2-4 GB RAM, 1-2 CPU cores

4. **Redis**
   - Caching
   - Sessions
   - Simple queues
   - **Resource:** ~1-2 GB RAM, 0.5 CPU core

5. **API Gateway / Reverse Proxy** (Nginx or Cloudflare Workers)
   - If Nginx on VPS: ~0.5 GB RAM
   - If Cloudflare Workers: No VPS resources

6. **Monitoring** (Prometheus + Grafana)
   - Prometheus: ~1-2 GB RAM
   - Grafana: ~0.5-1 GB RAM

**Total Estimated Usage:**
- **RAM:** 8-14 GB (with 8 GB VPS, expect ~70-80% usage)
- **CPU:** 4-6 cores (moderate load)
- **Storage:** 50-100 GB (OS + containers + database)

---

## Phase 2: 10k Users
**Timeline: Post-launch scaling**

### VPS Count: **2-3 VPS Instances**

### VPS 1: Application Servers (API + Workers)
**Specifications:**
- **CPU:** 4-6 vCPU cores
- **RAM:** 8-16 GB
- **Storage:** 100 GB SSD
- **Purpose:** Backend API services and background workers
- **Count:** 2 VPS (load balanced for high availability)

### VPS 2: Database Server
**Specifications:**
- **CPU:** 4-6 vCPU cores
- **RAM:** 16-32 GB (database needs more RAM)
- **Storage:** 200-500 GB SSD (database growth)
- **Purpose:** PostgreSQL primary instance
- **Count:** 1 VPS

**Optional VPS 3: Redis + Monitoring**
- **CPU:** 2-4 vCPU cores
- **RAM:** 8-16 GB
- **Storage:** 100 GB SSD
- **Purpose:** Redis cluster, Prometheus, Grafana
- **Count:** 1 VPS (or can run on application servers)

**Total Phase 2:**
- **2-3 VPS instances**
- **Total Cost:** ~$50-100/month

---

## Phase 3: 100k Users
**Timeline: Kubernetes introduction**

### VPS Count: **4-6 VPS Instances**

### Kubernetes Cluster (k3s):
- **Master Node:** 1 VPS
  - **CPU:** 2-4 vCPU cores
  - **RAM:** 4-8 GB
  - **Storage:** 100 GB SSD

- **Worker Nodes:** 2-3 VPS
  - **CPU:** 4-8 vCPU cores each
  - **RAM:** 8-16 GB each
  - **Storage:** 100-200 GB SSD each
  - **Purpose:** Run API services, workers, gateway

### Database Server:
- **Primary:** 1 VPS
  - **CPU:** 6-8 vCPU cores
  - **RAM:** 32-64 GB
  - **Storage:** 500 GB - 1 TB SSD

- **Read Replica:** 1 VPS (optional initially)
  - **CPU:** 4-6 vCPU cores
  - **RAM:** 16-32 GB
  - **Storage:** 500 GB SSD

### Redis/Monitoring:
- **1 VPS** (or can be in Kubernetes)
  - **CPU:** 4 vCPU cores
  - **RAM:** 16 GB
  - **Storage:** 200 GB SSD

**Total Phase 3:**
- **4-6 VPS instances**
- **Total Cost:** ~$200-400/month

---

## Phase 4: 1M Users
**Timeline: Enterprise scale**

### VPS Count: **8-12+ VPS Instances**

### Kubernetes Cluster:
- **Master Nodes:** 1-3 VPS (high availability)
- **Worker Nodes:** 4-6 VPS
  - Larger instances (8-16 vCPU, 16-32 GB RAM each)

### Database:
- **Primary:** 1 VPS (larger instance)
- **Read Replicas:** 2-3 VPS
- **Backup/Archive:** 1 VPS

### Dedicated Services:
- **Redis Cluster:** 2-3 VPS
- **Monitoring/Logging:** 1-2 VPS
- **API Gateway:** 1-2 VPS (if not using Cloudflare Workers)

**Total Phase 4:**
- **8-12+ VPS instances**
- **Total Cost:** ~$500-1500/month

---

## Recommended Starting Configuration (3-Day Deployment)

### For Initial Launch (Phase 1):

**Option A: Single VPS (Recommended)**
```
1x VPS
- CPU: 6 vCPU cores
- RAM: 16 GB
- Storage: 200 GB SSD
- Network: 1 Gbps
- Cost: ~$25-35/month
```

**Why this configuration:**
- Handles all services comfortably
- Room for growth to ~5k users
- Can run all containers without resource contention
- Allows for monitoring and logging without impact
- Easy to scale vertically if needed

**Option B: Budget-Conscious (Minimum)**
```
1x VPS
- CPU: 4 vCPU cores
- RAM: 8 GB
- Storage: 100 GB SSD
- Network: 1 Gbps
- Cost: ~$15-20/month
```

**Trade-offs:**
- Tighter resource constraints
- May need to optimize earlier
- Monitoring might be lighter
- Good for testing/validation

---

## Service Resource Allocation (Phase 1)

### On Single 16 GB VPS:

| Service | RAM | CPU | Notes |
|---------|-----|-----|-------|
| PostgreSQL | 4-6 GB | 2 cores | Primary database |
| Backend API | 2-3 GB | 2 cores | All API services |
| Background Workers | 1-2 GB | 1 core | Async jobs |
| Redis | 1-2 GB | 0.5 core | Cache & sessions |
| Nginx/Proxy | 0.5 GB | 0.5 core | API gateway |
| Prometheus | 1 GB | 0.5 core | Metrics |
| Grafana | 0.5 GB | 0.5 core | Dashboards |
| System/OS | 1-2 GB | - | OS overhead |
| **Total** | **~12-15 GB** | **~6-7 cores** | 75-90% utilization |

---

## Contabo VPS Recommendations

Based on Contabo's offerings, recommended plans:

### For Phase 1 (Launch):

**VPS M (Medium) - Recommended**
- 6 vCPU cores
- 16 GB RAM
- 200 GB SSD
- 1 Gbps network
- **Price:** ~€8-12/month (~$10-15/month)

**VPS L (Large) - If expecting higher load**
- 8 vCPU cores
- 32 GB RAM
- 400 GB SSD
- 1 Gbps network
- **Price:** ~€15-20/month (~$18-25/month)

---

## Scaling Strategy

### Vertical Scaling (Phase 1):
- Start with single VPS
- Monitor resource usage
- Upgrade VPS size if CPU/RAM consistently >80%
- Upgrade storage if database grows

### Horizontal Scaling (Phase 2+):
- Add second VPS for API services (load balancing)
- Separate database to dedicated VPS
- Add Redis to separate VPS or keep on app servers
- Introduce Kubernetes when managing 3+ VPS becomes complex

---

## Important Considerations

### 1. Database Growth
- PostgreSQL database will grow over time
- Plan for 2-3x initial storage needs
- Consider separate database VPS early if data grows quickly

### 2. Frontend Hosting
- Frontends are served from object storage + CDN
- **No VPS resources needed** for frontend hosting
- This is a major cost savings

### 3. Monitoring Overhead
- Prometheus and Grafana consume resources
- Can run on same VPS initially
- Move to separate VPS at Phase 2 if needed

### 4. Backup Storage
- Backups stored in object storage (not VPS disk)
- VPS storage only for running services
- Reduces VPS storage requirements

### 5. Disaster Recovery
- DR infrastructure on GCP (cold standby)
- **No additional Contabo VPS needed** for DR
- Only provisioned during actual disaster

---

## Cost Summary

| Phase | VPS Count | Monthly Cost (Est.) |
|-------|-----------|---------------------|
| Phase 1 (100-1k) | 1 | $15-35 |
| Phase 2 (10k) | 2-3 | $50-100 |
| Phase 3 (100k) | 4-6 | $200-400 |
| Phase 4 (1M) | 8-12+ | $500-1500 |

**Note:** Costs are for Contabo VPS only. Additional costs:
- Object storage: $5-20/month
- Cloudflare: Free tier or $20/month (Pro)
- Domain: $10-15/year
- Monitoring tools: Free to $50/month

---

## Recommendation for 3-Day Deployment

**Start with:**
- **1x VPS M or L from Contabo**
  - 6-8 vCPU cores
  - 16 GB RAM
  - 200 GB SSD
  - Cost: ~$20-30/month

**Rationale:**
- Sufficient for all services
- Room for growth
- Easy to manage
- Can scale vertically if needed
- Cost-effective for launch

**After launch:**
- Monitor resource usage for 1-2 weeks
- If consistently >80% CPU or RAM, consider:
  - Vertical scaling (upgrade VPS)
  - Or horizontal scaling (add second VPS)

---

## Next Steps

1. **Day 1:** Provision 1x VPS (16 GB RAM, 6 vCPU, 200 GB SSD)
2. **Deploy all services** on single VPS
3. **Monitor** resource usage
4. **Scale** based on actual usage patterns

---

*Last Updated: January 26, 2025*
