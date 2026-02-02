# 3-Day Production Deployment Plan
## B2 Shopping Platform Infrastructure & Deployment

**Timeline:** 3 Days  
**Status:** Code Ready (Frontend & Backend)  
**Focus:** Infrastructure, Deployment, and Cloud Engineering Only

---

## Overview

This plan focuses exclusively on infrastructure and deployment. All application code (React frontends and NestJS backend) is already complete and ready for deployment.

**Goal:** Get a production-ready, secure, monitored system live in 3 days.

---

## Day 1: Core Infrastructure & Database
**Critical Path: Get infrastructure provisioned and database running**

### Morning Session (4-5 hours)

#### 1. Terraform Setup
**Priority: CRITICAL**

**Prerequisites:**
- [ ] Create Contabo account (if not already done)
- [ ] Generate Contabo API credentials
  - [ ] Log into Contabo customer panel
  - [ ] Navigate to API section
  - [ ] Create API client ID and secret
  - [ ] Store credentials securely

**Terraform Configuration:**
- [ ] Install Terraform (if not already installed)
- [ ] Create Terraform configuration files
  - [ ] `main.tf` - Provider and resources
  - [ ] `variables.tf` - Input variables
  - [ ] `terraform.tfvars` - Sensitive values (add to .gitignore)
- [ ] Configure Contabo Terraform provider
  ```hcl
  terraform {
    required_providers {
      contabo = {
        source = "contabo/contabo"
        version = "~> 1.0"  # Check latest version
      }
    }
  }
  
  provider "contabo" {
    oauth2_client_id     = var.contabo_client_id
    oauth2_client_secret = var.contabo_client_secret
    oauth2_token_url     = "https://auth.contabo.com/auth/realms/contabo/protocol/openid-connect/token"
    api                  = "https://api.contabo.com"
  }
  ```
- [ ] Create VPS instance resource
  - [ ] Choose appropriate VPS size (start with 4-8GB RAM)
  - [ ] Select region/data center
  - [ ] Configure image (Ubuntu 22.04 LTS recommended)
  - [ ] Set up SSH keys
- [ ] Set up remote state backend
  - [ ] Quick option: S3-compatible storage or local for now
  - [ ] Configure state locking (if using remote backend)
- [ ] Initialize and apply Terraform
  ```bash
  terraform init
  terraform plan  # Review changes
  terraform apply  # Provision VPS
  ```
- [ ] Verify VPS instance created
  - [ ] Check Contabo dashboard
  - [ ] Note IP address
- [ ] Verify SSH access
  - [ ] Test SSH connection
  - [ ] Verify key-based authentication works

**Deliverable:** VPS instance running and accessible via Terraform

**Note:** Contabo has an official Terraform provider available at:
- Terraform Registry: https://registry.terraform.io/providers/contabo/contabo/latest
- GitHub: https://github.com/contabo/terraform-provider-contabo
- API Documentation: https://api.contabo.com/

#### 2. Database Setup
**Priority: CRITICAL**

- [ ] Install PostgreSQL on VPS
  - [ ] Use official PostgreSQL Docker image or apt install
  - [ ] Configure basic postgresql.conf
- [ ] Create database and initial schema
  - [ ] Run database migrations from backend codebase
  - [ ] Verify schema creation
- [ ] Set up basic connection pooling
  - [ ] Install PgBouncer or configure application-level pooling
  - [ ] Test connection from local machine
- [ ] Configure database credentials
  - [ ] Store credentials in secrets management
  - [ ] Document connection strings

**Deliverable:** Database accessible and schema deployed

### Afternoon Session (4-5 hours)

#### 3. Object Storage Setup
**Priority: HIGH**

- [ ] Set up S3-compatible storage
  - [ ] Option A: Contabo Object Storage (if available)
  - [ ] Option B: External provider (DigitalOcean Spaces, Backblaze B2)
  - [ ] Option C: Cloudflare R2 (easiest integration)
- [ ] Create required buckets:
  - [ ] `frontend` - for React app builds
  - [ ] `uploads` - for user/vendor uploads
  - [ ] `backups` - for database backups
- [ ] Configure access keys
  - [ ] Create IAM user/service account
  - [ ] Generate access keys
  - [ ] Store keys in secrets management

**Deliverable:** Object storage configured with buckets

#### 4. Basic Backup Setup
**Priority: HIGH**

- [ ] Create backup script
  - [ ] Daily pg_dump script
  - [ ] Compress backup files
  - [ ] Upload to object storage `backups` bucket
- [ ] Configure cron job for daily backups
- [ ] Test backup creation
- [ ] Test restore procedure once
  - [ ] Restore to test database
  - [ ] Verify data integrity

**Deliverable:** Automated daily backups working

#### 5. Container Registry Setup
**Priority: HIGH**

- [ ] Set up container registry
  - [ ] Option A: Docker Hub (free tier, fastest)
  - [ ] Option B: Google Container Registry (GCR)
  - [ ] Option C: Private registry on VPS (if needed)
- [ ] Build backend Docker image
  - [ ] Create/verify Dockerfile
  - [ ] Build image
  - [ ] Tag with version
  - [ ] Push to registry
- [ ] Build frontend images (if containerized)
  - [ ] Or prepare static build artifacts

**Deliverable:** Container images in registry

### Evening Session (2-3 hours)

#### 6. Docker Compose Configuration
**Priority: HIGH**

- [ ] Create docker-compose.yml
  - [ ] Backend service
  - [ ] Database service (if using Docker)
  - [ ] Redis service
  - [ ] Nginx service (if needed)
- [ ] Configure environment variables
  - [ ] Create .env.example file
  - [ ] Document all required variables
- [ ] Test locally
  - [ ] Start all services
  - [ ] Verify inter-service communication
  - [ ] Test health checks

**Deliverable:** Docker Compose configuration ready

---

## Day 2: Backend Deployment & Cloudflare
**Critical Path: Get backend API running and accessible**

### Morning Session (4-5 hours)

#### 1. Backend Deployment
**Priority: CRITICAL**

- [ ] Deploy backend container to VPS
  - [ ] Pull image from registry
  - [ ] Configure docker-compose or manual docker run
  - [ ] Set up environment variables from secrets
- [ ] Configure environment variables
  - [ ] Database connection string
  - [ ] Redis connection
  - [ ] JWT secrets
  - [ ] API keys (payment, email, etc.)
  - [ ] Object storage credentials
- [ ] Test backend endpoints
  - [ ] Health check endpoint (/health)
  - [ ] Database connectivity
  - [ ] Redis connectivity
- [ ] Test authentication
  - [ ] User registration endpoint
  - [ ] User login endpoint
  - [ ] JWT token generation
  - [ ] Protected endpoint access

**Deliverable:** Backend API responding and functional

#### 2. Redis Setup
**Priority: HIGH**

- [ ] Deploy Redis container
  - [ ] Use official Redis Docker image
  - [ ] Configure persistence (optional for now)
- [ ] Integrate with backend
  - [ ] Update backend config with Redis connection
  - [ ] Test session storage
  - [ ] Test caching (if implemented)
- [ ] Verify Redis connectivity
  - [ ] Test from backend application
  - [ ] Monitor Redis logs

**Deliverable:** Redis running and integrated

### Afternoon Session (4-5 hours)

#### 3. Cloudflare Setup
**Priority: CRITICAL**

- [ ] Configure DNS
  - [ ] Add domain to Cloudflare
  - [ ] Point A record to VPS IP address
  - [ ] Configure subdomains (if needed)
    - [ ] api.yourdomain.com → VPS IP
    - [ ] app.yourdomain.com → Object storage/CDN
- [ ] Set up CDN and caching
  - [ ] Configure caching rules
  - [ ] Set cache levels (Standard or Aggressive)
  - [ ] Configure cache purging
- [ ] Configure basic WAF rules
  - [ ] Enable managed ruleset
  - [ ] Set security level (Medium)
  - [ ] Configure rate limiting (if needed)
- [ ] Set up TLS/SSL
  - [ ] Enable automatic HTTPS
  - [ ] Force HTTPS redirect
  - [ ] Verify certificate issuance
- [ ] Test DNS propagation
  - [ ] Verify domain resolves correctly
  - [ ] Test from multiple locations

**Deliverable:** Cloudflare configured and DNS working

#### 4. API Gateway / Reverse Proxy
**Priority: HIGH**

- [ ] Choose and deploy API gateway
  - [ ] Option A: Cloudflare Workers (serverless, edge)
  - [ ] Option B: Nginx reverse proxy on VPS (simpler, faster)
- [ ] Configure routing
  - [ ] Route /api/* to backend service
  - [ ] Route /health to backend health check
  - [ ] Configure CORS headers
- [ ] Set up authentication validation
  - [ ] Validate JWT tokens at gateway (optional)
  - [ ] Or let backend handle authentication
- [ ] Configure rate limiting
  - [ ] Per-IP rate limits
  - [ ] Per-endpoint limits (if needed)
- [ ] Test API routing
  - [ ] Verify requests reach backend
  - [ ] Test CORS from frontend
  - [ ] Verify rate limiting works

**Deliverable:** API gateway routing requests correctly

#### 5. Frontend Deployment
**Priority: CRITICAL**

- [ ] Build React applications
  - [ ] Customer app: `npm run build`
  - [ ] Vendor app: `npm run build`
  - [ ] Admin app: `npm run build`
- [ ] Configure environment variables
  - [ ] API_BASE_URL (point to API gateway)
  - [ ] CDN_BASE_URL
  - [ ] Other frontend config
- [ ] Upload to object storage
  - [ ] Upload customer app to `frontend/customer/`
  - [ ] Upload vendor app to `frontend/vendor/`
  - [ ] Upload admin app to `frontend/admin/`
- [ ] Configure Cloudflare to serve from object storage
  - [ ] Set up Workers or Page Rules
  - [ ] Or configure origin pull from object storage
  - [ ] Configure SPA routing (all routes → index.html)
- [ ] Test frontend → API connectivity
  - [ ] Open customer app in browser
  - [ ] Test login flow
  - [ ] Verify API calls work
  - [ ] Test vendor app
  - [ ] Test admin app

**Deliverable:** All three frontend apps accessible and functional

### Evening Session (2-3 hours)

#### 6. End-to-End Testing
**Priority: CRITICAL**

- [ ] Test customer application flow
  - [ ] User registration
  - [ ] User login
  - [ ] Browse products
  - [ ] Add to cart
  - [ ] Checkout process
  - [ ] Order placement
- [ ] Test vendor application flow
  - [ ] Vendor login
  - [ ] Product management
  - [ ] Order management
  - [ ] Analytics/view
- [ ] Test admin application flow
  - [ ] Admin login
  - [ ] User management
  - [ ] Vendor management
  - [ ] Platform configuration
- [ ] Fix critical issues
  - [ ] Document any bugs found
  - [ ] Fix blocking issues
  - [ ] Verify fixes

**Deliverable:** All three apps working end-to-end

---

## Day 3: Security, Monitoring & Production Hardening
**Critical Path: Make it production-ready and monitored**

### Morning Session (4-5 hours)

#### 1. Security Hardening
**Priority: CRITICAL**

- [ ] Configure firewall (UFW)
  - [ ] Allow SSH (port 22) - key-only
  - [ ] Allow HTTP (port 80)
  - [ ] Allow HTTPS (port 443)
  - [ ] Deny all other ports
  - [ ] Configure database port (only from app servers)
- [ ] Set up Fail2Ban
  - [ ] Install Fail2Ban
  - [ ] Configure SSH protection
  - [ ] Configure HTTP protection (if needed)
  - [ ] Test ban functionality
- [ ] Secure SSH access
  - [ ] Disable password authentication
  - [ ] Enable key-only authentication
  - [ ] Change default SSH port (optional)
  - [ ] Configure SSH key access
- [ ] Review and secure secrets
  - [ ] Verify no secrets in code
  - [ ] Rotate default passwords
  - [ ] Verify secrets in secure storage
- [ ] Add security headers
  - [ ] HSTS header
  - [ ] CSP header (Content Security Policy)
  - [ ] X-Frame-Options
  - [ ] X-Content-Type-Options
  - [ ] Configure in Nginx or application

**Deliverable:** System security hardened

#### 2. Basic Monitoring Setup
**Priority: HIGH**

- [ ] Set up Prometheus (quick setup)
  - [ ] Deploy Prometheus container
  - [ ] Configure basic scraping
  - [ ] Expose metrics from backend
- [ ] Set up Grafana
  - [ ] Deploy Grafana container
  - [ ] Connect to Prometheus
  - [ ] Create basic dashboard
    - [ ] API request rate
    - [ ] Error rate
    - [ ] Response time
    - [ ] Database connections
- [ ] Set up uptime monitoring
  - [ ] Create UptimeRobot account (free)
  - [ ] Add monitors for:
    - [ ] API health endpoint
    - [ ] Customer app
    - [ ] Vendor app
    - [ ] Admin app
  - [ ] Configure alert notifications (email/Slack)
- [ ] Configure basic alerts
  - [ ] Service down alerts
  - [ ] High error rate alerts
  - [ ] Database connection issues
  - [ ] Disk space warnings

**Deliverable:** Monitoring and alerting operational

#### 3. CI/CD Pipeline (Minimal)
**Priority: MEDIUM**

- [ ] Set up GitHub Actions workflow
  - [ ] Create .github/workflows/deploy.yml
  - [ ] Configure build step
  - [ ] Configure test step (if tests exist)
  - [ ] Configure image build and push
- [ ] Configure deployment
  - [ ] Manual deployment trigger (for now)
  - [ ] Or automated on tag/release
- [ ] Document deployment process
  - [ ] Step-by-step deployment guide
  - [ ] Rollback procedure
  - [ ] Environment variable checklist

**Deliverable:** CI/CD pipeline configured (can be manual for now)

### Afternoon Session (3-4 hours)

#### 4. Documentation & Runbooks
**Priority: HIGH**

- [ ] Document infrastructure setup
  - [ ] VPS specifications
  - [ ] Network configuration
  - [ ] Service architecture diagram
  - [ ] IP addresses and domains
- [ ] Create deployment runbook
  - [ ] Pre-deployment checklist
  - [ ] Deployment steps
  - [ ] Post-deployment verification
  - [ ] Common issues and solutions
- [ ] Document rollback procedure
  - [ ] How to rollback application
  - [ ] How to rollback database migrations
  - [ ] How to restore from backup
- [ ] Create incident response checklist
  - [ ] Service down procedure
  - [ ] Database issues
  - [ ] High error rate
  - [ ] Security incident

**Deliverable:** Complete operational documentation

#### 5. Disaster Recovery (Minimal)
**Priority: MEDIUM**

- [ ] Document DR procedure
  - [ ] Step-by-step recovery process
  - [ ] Contact information
  - [ ] Recovery time estimates
- [ ] Create GCP Terraform skeleton
  - [ ] Don't provision yet (cold standby)
  - [ ] Create basic structure
  - [ ] Document provisioning steps
- [ ] Test backup restore one more time
  - [ ] Full restore test
  - [ ] Verify data integrity
  - [ ] Document any issues

**Deliverable:** DR procedure documented

#### 6. Final Testing & Optimization
**Priority: HIGH**

- [ ] Load testing (basic)
  - [ ] Test with 10-50 concurrent users
  - [ ] Identify bottlenecks
  - [ ] Document performance baseline
- [ ] Performance tuning
  - [ ] Database indexes (verify critical queries)
  - [ ] Connection pool sizing
  - [ ] Redis caching (if applicable)
  - [ ] CDN caching rules
- [ ] Fix any critical bugs
  - [ ] Address issues from testing
  - [ ] Verify fixes
- [ ] Verify all three apps work end-to-end
  - [ ] Final smoke test of all flows
  - [ ] Cross-browser testing (Chrome, Firefox, Safari)
  - [ ] Mobile responsiveness check

**Deliverable:** System optimized and tested

### Evening Session (2-3 hours)

#### 7. Production Readiness Checklist
**Priority: CRITICAL**

- [ ] Verify all services running
  - [ ] Backend API
  - [ ] Database
  - [ ] Redis
  - [ ] Frontend apps
  - [ ] Monitoring
- [ ] Test backup/restore
  - [ ] Verify backup created today
  - [ ] Test restore to staging/test DB
- [ ] Verify monitoring alerts work
  - [ ] Test alert triggers
  - [ ] Verify notifications received
- [ ] Document known issues/limitations
  - [ ] List any known bugs
  - [ ] Document workarounds
  - [ ] Create backlog of improvements
- [ ] Prepare handoff documentation
  - [ ] Access credentials (securely stored)
  - [ ] Architecture overview
  - [ ] Operational procedures
  - [ ] Contact information

**Deliverable:** Production-ready system

---

## What to Skip (For Now)

These items can be deferred to post-launch:

- [ ] Kubernetes (use Docker Compose for now)
- [ ] Read replicas (single DB is fine initially)
- [ ] Advanced message queues (use Redis simple queues)
- [ ] Complex API gateway features (basic routing is enough)
- [ ] Multi-region deployment
- [ ] Advanced monitoring (APM, distributed tracing)
- [ ] Automated disaster recovery (documented procedure is enough)
- [ ] Cost optimization (optimize after launch)
- [ ] Advanced security features (WAF, DDoS beyond Cloudflare basic)
- [ ] Automated scaling (manual scaling is fine initially)

---

## Critical Success Factors

### 1. Parallel Work
- **Person 1:** Infrastructure (Terraform, VPS, Database)
- **Person 2:** Deployment (Containers, Cloudflare, Frontend)
- **Person 3:** Testing & Documentation

### 2. Use Managed Services
- Cloudflare for edge/CDN (don't build your own)
- Managed object storage (don't manage storage servers)
- UptimeRobot for monitoring (quick setup)

### 3. Start Simple
- Docker Compose, not Kubernetes
- Nginx reverse proxy, not complex API gateway
- Basic monitoring, not full observability stack

### 4. Test Incrementally
- Don't wait until end to test
- Test after each major component
- Fix issues immediately

### 5. Document As You Go
- Don't leave documentation for later
- Document decisions and configurations
- Create runbooks during setup

---

## Day-by-Day Priorities

### Day 1 Must-Have:
- ✅ VPS running and accessible
- ✅ Database accessible with schema
- ✅ Object storage working
- ✅ Backend can connect to database

### Day 2 Must-Have:
- ✅ Backend API responding
- ✅ Frontends accessible via Cloudflare
- ✅ All three apps can authenticate
- ✅ Basic end-to-end flow works

### Day 3 Must-Have:
- ✅ Security hardened
- ✅ Monitoring in place
- ✅ Backup verified
- ✅ Documentation complete

---

## Risk Mitigation Strategies

### If Terraform/Contabo Provider Has Issues:
- **Fallback:** Manually provision VPS through Contabo web interface
- **Action:** 
  - Provision VPS manually (takes ~5-10 minutes)
  - Use Terraform for configuration management after provisioning
  - Or use Ansible/configuration management tools
- **Time saved:** 1-2 hours
- **Note:** Contabo Terraform provider may have some limitations or bugs. Check GitHub issues if problems arise.

### If Object Storage Setup is Complex:
- **Fallback:** Use Cloudflare R2 (easiest integration)
- **Alternative:** Start with VPS disk storage, migrate later
- **Time saved:** 1-2 hours

### If Monitoring Setup is Slow:
- **Fallback:** Use UptimeRobot + basic application logs
- **Action:** Add Prometheus/Grafana post-launch
- **Time saved:** 2-3 hours

### If CI/CD is Complex:
- **Fallback:** Manual deployment is acceptable for launch
- **Action:** Document manual process, automate later
- **Time saved:** 2-3 hours

### If Database Migrations Fail:
- **Fallback:** Manual schema creation
- **Action:** Run SQL scripts directly, fix migration tool later
- **Time saved:** 1 hour

### If Frontend Build Fails:
- **Fallback:** Serve from VPS temporarily
- **Action:** Fix build process, migrate to object storage later
- **Time saved:** 1-2 hours

---

## Quick Reference: Essential Commands

### Terraform
```bash
terraform init
terraform plan
terraform apply
```

### Docker
```bash
docker-compose up -d
docker-compose logs -f
docker-compose down
```

### Database
```bash
# Backup (B2 Shopping DB: b2_shopping)
pg_dump -h localhost -U postgres b2_shopping > backup.sql

# Restore
psql -h localhost -U postgres b2_shopping < backup.sql
```

### Cloudflare
- DNS: Add A record pointing to VPS IP
- SSL/TLS: Enable "Full" or "Full (strict)"
- Caching: Set to "Standard" or "Aggressive"

### Monitoring
```bash
# Check service status
docker-compose ps

# View logs
docker-compose logs -f service-name

# Check disk space
df -h
```

---

## Post-Launch Priorities (Week 1-2)

After successful launch, prioritize:

1. **Automation**
   - Fully automated CI/CD
   - Automated backups verification
   - Automated scaling alerts

2. **Optimization**
   - Database query optimization
   - CDN caching rules
   - Connection pool tuning

3. **Enhanced Monitoring**
   - Detailed Grafana dashboards
   - Application performance monitoring
   - Business metrics tracking

4. **Security Enhancements**
   - Regular security scans
   - Dependency updates
   - Advanced WAF rules

5. **Disaster Recovery**
   - Automated DR infrastructure provisioning
   - Regular DR drills
   - Improved RTO/RPO

---

## Success Criteria

The deployment is successful when:

- ✅ All three applications (customer, vendor, admin) are accessible
- ✅ Users can register, login, and use core features
- ✅ Backend API is responding correctly
- ✅ Database is backed up daily
- ✅ Monitoring alerts are configured
- ✅ Security hardening is complete
- ✅ Documentation is available
- ✅ Team can deploy updates manually

---

**Remember:** Perfect is the enemy of done. Get it working, get it secure, get it monitored. Optimize and automate after launch.

---

*Last Updated: January 26, 2025*
