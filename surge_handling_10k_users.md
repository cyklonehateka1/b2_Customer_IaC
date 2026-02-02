# Handling User Surge to 10k Users
## Emergency Scaling and Phase 2 Migration Guide

---

## Overview

This guide outlines how to handle a sudden surge from 100-1k users to 10k users. It covers immediate actions, short-term scaling, and proper Phase 2 architecture implementation.

---

## Detection: How to Know You're Hitting 10k Users

### Key Metrics to Monitor:

1. **User Metrics:**
   - Active users per day > 5,000
   - Concurrent users > 500-1,000
   - New registrations > 500/day

2. **Performance Metrics:**
   - API response time > 500ms (p95)
   - Error rate > 1%
   - Database connection pool exhaustion
   - CPU usage consistently > 80%
   - RAM usage consistently > 85%

3. **Infrastructure Metrics:**
   - VPS CPU load average > 6 (on 6-core VPS)
   - Database connections maxed out
   - Redis memory usage > 80%
   - Disk I/O wait times increasing

### Alerting Thresholds:

Set up alerts for:
- CPU > 80% for 5+ minutes
- RAM > 85% for 5+ minutes
- API latency p95 > 500ms
- Error rate > 1%
- Database connection pool > 80% utilized

---

## Immediate Actions (0-2 Hours)
**Goal: Keep system running while planning proper scaling**

### 1. Vertical Scaling (Quick Fix)
**Time: 15-30 minutes**

- [ ] **Upgrade current VPS** (if possible)
  - Upgrade from 16 GB to 32 GB RAM
  - Upgrade from 6 vCPU to 8-10 vCPU
  - This buys you time (2-4 hours to days)

- [ ] **Optimize Current Resources**
  - Increase database connection pool size
  - Increase Redis maxmemory
  - Tune PostgreSQL shared_buffers
  - Restart services to clear memory leaks

- [ ] **Enable Aggressive Caching**
  - Increase Redis TTL for frequently accessed data
  - Enable CDN caching for API responses (if possible)
  - Cache database query results more aggressively

**Result:** System can handle 2-5k users temporarily

### 2. Rate Limiting (Protect System)
**Time: 30 minutes**

- [ ] **Enable Cloudflare Rate Limiting**
  - Set per-IP rate limits
  - Set per-endpoint rate limits
  - Protect critical endpoints (login, checkout)

- [ ] **Application-Level Rate Limiting**
  - Enable rate limiting in NestJS
  - Limit concurrent requests per user
  - Queue requests if overloaded

**Result:** Prevents system overload, maintains stability

### 3. Database Optimization (Quick Wins)
**Time: 1-2 hours**

- [ ] **Add Critical Indexes**
  - Identify slow queries from logs
  - Add indexes for frequently queried columns
  - Optimize JOIN queries

- [ ] **Connection Pooling**
  - Install and configure PgBouncer
  - Set pool size: 50-100 connections
  - Enable transaction pooling mode

- [ ] **Query Optimization**
  - Review slow query log
  - Add EXPLAIN ANALYZE to slow queries
  - Optimize N+1 queries in code

**Result:** Database can handle 2-3x more load

---

## Short-Term Actions (2-24 Hours)
**Goal: Scale horizontally to handle 10k users**

### 4. Add Second VPS for API Services
**Time: 2-4 hours**

#### Step 1: Provision Second VPS
- [ ] Provision new VPS (same specs as current: 16 GB RAM, 6 vCPU)
- [ ] Configure networking and firewall
- [ ] Set up SSH access

#### Step 2: Deploy Backend Services
- [ ] Pull backend Docker image
- [ ] Configure environment variables
- [ ] Connect to same database (shared)
- [ ] Connect to same Redis (shared)
- [ ] Test health endpoints

#### Step 3: Set Up Load Balancing
**Option A: Cloudflare Load Balancing (Easiest)**
- [ ] Configure Cloudflare Load Balancer
- [ ] Add both VPS IPs as origins
- [ ] Set up health checks
- [ ] Configure load balancing algorithm (round-robin or least connections)

**Option B: Nginx Load Balancer (More Control)**
- [ ] Install Nginx on one VPS (or third VPS)
- [ ] Configure upstream servers (both API VPS)
- [ ] Set up health checks
- [ ] Configure load balancing (round-robin, least_conn, ip_hash)
- [ ] Update Cloudflare DNS to point to load balancer

#### Step 4: Verify Load Distribution
- [ ] Test API calls from multiple locations
- [ ] Verify requests are distributed
- [ ] Monitor both servers' resource usage
- [ ] Check logs on both servers

**Result:** API capacity doubled, can handle 5-10k users

### 5. Separate Database to Dedicated VPS
**Time: 3-6 hours** (if needed)

#### When to Do This:
- Database is the bottleneck
- Database CPU/RAM consistently > 80%
- Database queries are slow despite optimization

#### Steps:
- [ ] Provision dedicated database VPS
  - **Specs:** 32 GB RAM, 6-8 vCPU, 500 GB SSD
- [ ] Install PostgreSQL
- [ ] Create database and schema
- [ ] **Migrate data:**
  - Option A: pg_dump from old, restore to new (downtime)
  - Option B: Set up replication, then switch (zero downtime)
- [ ] Update connection strings in all services
- [ ] Test database connectivity
- [ ] Monitor performance

**Result:** Database has dedicated resources, better performance

### 6. Optimize Redis and Caching
**Time: 1-2 hours**

- [ ] **Review Redis Usage**
  - Check memory usage patterns
  - Identify cache hit/miss rates
  - Review TTL settings

- [ ] **Optimize Cache Strategy**
  - Cache frequently accessed data longer
  - Implement cache warming for critical data
  - Use Redis for session storage (if not already)

- [ ] **Scale Redis** (if needed)
  - Move Redis to separate VPS if on same server as API
  - Or increase Redis maxmemory on current setup
  - Consider Redis Sentinel for high availability

**Result:** Reduced database load, faster response times

---

## Proper Phase 2 Architecture (1-3 Days)
**Goal: Implement proper Phase 2 setup per blueprint**

### 7. Complete Phase 2 Infrastructure

#### Architecture Overview:
```
┌─────────────────┐
│  Cloudflare CDN │
│  (Load Balancer) │
└────────┬────────┘
         │
    ┌────┴────┐
    │         │
┌───▼───┐ ┌──▼───┐
│ API 1 │ │ API 2│  (2x VPS - Load Balanced)
└───┬───┘ └──┬───┘
    │        │
    └───┬────┘
        │
┌───────▼────────┐
│   PostgreSQL   │  (1x VPS - Dedicated)
└───────┬────────┘
        │
┌───────▼────────┐
│     Redis      │  (1x VPS or shared)
└────────────────┘
```

#### VPS Configuration:

**VPS 1 & 2: Application Servers**
- **Count:** 2 VPS
- **Specs:** 16 GB RAM, 6 vCPU, 100 GB SSD each
- **Services:**
  - Backend API services (NestJS)
  - Background workers
  - Nginx/API Gateway (on one or both)
- **Load Balancing:** Cloudflare or Nginx

**VPS 3: Database Server**
- **Count:** 1 VPS
- **Specs:** 32 GB RAM, 6-8 vCPU, 500 GB SSD
- **Services:**
  - PostgreSQL primary
  - PgBouncer (connection pooling)

**VPS 4 (Optional): Redis + Monitoring**
- **Count:** 1 VPS
- **Specs:** 16 GB RAM, 4 vCPU, 100 GB SSD
- **Services:**
  - Redis
  - Prometheus
  - Grafana

**Total: 3-4 VPS instances**

### 8. Implementation Steps

#### Day 1: Infrastructure Setup
- [ ] Provision all VPS instances via Terraform
- [ ] Configure networking and firewalls
- [ ] Set up SSH keys and access
- [ ] Install Docker on all servers
- [ ] Configure monitoring

#### Day 2: Service Migration
- [ ] Deploy PostgreSQL to dedicated VPS
- [ ] Set up database replication (if zero-downtime needed)
- [ ] Migrate data to new database server
- [ ] Update connection strings
- [ ] Deploy Redis to separate VPS (or keep on app servers)
- [ ] Deploy monitoring stack

#### Day 3: Load Balancing & Testing
- [ ] Set up load balancer (Cloudflare or Nginx)
- [ ] Deploy backend services to both API VPS
- [ ] Configure health checks
- [ ] Test load distribution
- [ ] Performance testing
- [ ] Verify all services working

### 9. Configuration Updates

#### Database Connection Pooling (PgBouncer)
```ini
# PgBouncer config
[databases]
b2_shopping = host=postgres-server port=5432 dbname=b2_shopping

[pgbouncer]
pool_mode = transaction
max_client_conn = 1000
default_pool_size = 50
```

#### Load Balancer Configuration (Nginx)
```nginx
upstream backend {
    least_conn;
    server api1.example.com:3000 max_fails=3 fail_timeout=30s;
    server api2.example.com:3000 max_fails=3 fail_timeout=30s;
    keepalive 32;
}

server {
    listen 80;
    server_name api.example.com;
    
    location / {
        proxy_pass http://backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
    
    # Health check endpoint
    location /health {
        access_log off;
        return 200 "healthy\n";
    }
}
```

#### Redis Configuration
```conf
# redis.conf
maxmemory 12gb
maxmemory-policy allkeys-lru
save ""  # Disable persistence if using for cache only
```

---

## Emergency Procedures

### If System is Already Overloaded:

#### 1. Enable Maintenance Mode (5 minutes)
- [ ] Set Cloudflare to "Under Attack" mode
- [ ] Show maintenance page to new users
- [ ] Allow existing sessions to complete
- [ ] This buys time to scale

#### 2. Quick Vertical Scale (15-30 minutes)
- [ ] Upgrade VPS immediately (if provider allows)
- [ ] Restart services with new resources
- [ ] Monitor for stability

#### 3. Emergency Horizontal Scale (1-2 hours)
- [ ] Provision second VPS (smaller instance OK for now)
- [ ] Deploy backend only (no database migration yet)
- [ ] Set up basic load balancing
- [ ] Point traffic to both servers

#### 4. Database Emergency Actions
- [ ] Increase connection pool size
- [ ] Add read-only queries to Redis cache
- [ ] Enable query result caching
- [ ] Temporarily disable non-critical features

---

## Monitoring During Surge

### Key Metrics to Watch:

1. **Application Metrics:**
   - Request rate (requests/second)
   - Response time (p50, p95, p99)
   - Error rate (%)
   - Active connections

2. **Infrastructure Metrics:**
   - CPU usage per VPS
   - RAM usage per VPS
   - Disk I/O
   - Network throughput

3. **Database Metrics:**
   - Connection pool usage
   - Query performance (slow queries)
   - Cache hit rate
   - Replication lag (if replicas)

4. **Business Metrics:**
   - Active users
   - Orders per minute
   - API calls per user
   - Failed transactions

### Alerting Rules:

```yaml
# Example Prometheus alerts
- alert: HighCPUUsage
  expr: cpu_usage > 80
  for: 5m

- alert: HighMemoryUsage
  expr: memory_usage > 85
  for: 5m

- alert: HighAPIResponseTime
  expr: api_response_time_p95 > 1000
  for: 5m

- alert: HighErrorRate
  expr: error_rate > 2
  for: 5m

- alert: DatabaseConnectionPoolExhausted
  expr: db_connections_active / db_connections_max > 0.9
  for: 2m
```

---

## Cost Impact

### Phase 1 (Current):
- 1x VPS: $20-30/month
- **Total: ~$25/month**

### Phase 2 (After Scaling):
- 2x API VPS: $20-30/month each = $40-60/month
- 1x Database VPS: $40-60/month
- 1x Redis/Monitoring VPS: $20-30/month (optional)
- **Total: $80-150/month**

**Cost Increase:** ~3-6x, but handles 10x more users

---

## Timeline Summary

### Immediate (0-2 hours):
1. Vertical scale current VPS
2. Enable rate limiting
3. Optimize database

### Short-term (2-24 hours):
4. Add second API VPS
5. Set up load balancing
6. Separate database (if needed)

### Proper Setup (1-3 days):
7. Complete Phase 2 architecture
8. All services properly separated
9. Monitoring and alerting configured

---

## Prevention: Proactive Scaling

### Signs You're Approaching 10k Users:

- **Week 1-2:** Monitor user growth rate
- **Week 2-3:** If growth > 20% week-over-week, start planning
- **Week 3-4:** Begin Phase 2 setup proactively

### Proactive Actions:

1. **Monitor Growth Trends**
   - Track daily active users
   - Project growth rate
   - Set alerts at 3k, 5k, 7k users

2. **Prepare Infrastructure**
   - Have Terraform configs ready
   - Test deployment procedures
   - Have VPS provisioning automated

3. **Load Testing**
   - Regular load tests (weekly)
   - Test with 5k, 10k, 15k simulated users
   - Identify bottlenecks early

4. **Documentation**
   - Keep scaling procedures documented
   - Have runbooks ready
   - Practice scaling in staging

---

## Checklist: Handling 10k User Surge

### Detection:
- [ ] Set up monitoring and alerts
- [ ] Track user growth metrics
- [ ] Monitor performance metrics

### Immediate Response:
- [ ] Vertical scale current VPS
- [ ] Enable rate limiting
- [ ] Optimize database queries
- [ ] Increase caching

### Short-term Scaling:
- [ ] Provision second API VPS
- [ ] Deploy backend to second VPS
- [ ] Set up load balancing
- [ ] Test load distribution

### Proper Phase 2:
- [ ] Separate database to dedicated VPS
- [ ] Set up PgBouncer connection pooling
- [ ] Deploy Redis to separate VPS (optional)
- [ ] Configure proper monitoring
- [ ] Update documentation

### Verification:
- [ ] Load test with 10k simulated users
- [ ] Verify all services working
- [ ] Monitor for 24-48 hours
- [ ] Document lessons learned

---

## Key Takeaways

1. **Monitor Early:** Set up alerts before you need them
2. **Vertical First:** Quick vertical scaling buys time
3. **Horizontal Next:** Add second VPS for API services
4. **Database Last:** Separate database only if it's the bottleneck
5. **Test Everything:** Load test before and after scaling
6. **Document:** Keep procedures documented for next time

---

## Emergency Contacts & Resources

- **Contabo Support:** For VPS provisioning issues
- **Cloudflare Support:** For DNS/CDN issues
- **Database Admin:** For database optimization
- **DevOps Team:** For infrastructure changes

---

*Last Updated: January 26, 2025*
