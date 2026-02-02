# Production-Grade B2 Shopping Cloud Operations Blueprint
## Expanded Version

*Generated: January 26, 2025*

---

## Document Overview

This document is the authoritative cloud, DevOps, and DevSecOps blueprint for the B2 Shopping platform consisting of customer, vendor, and admin applications. It prioritizes data integrity, cost efficiency, and disaster recovery while enabling growth from 100 users to 1 million users with minimal architectural changes.

---

## Table of Contents

1. Core Design Principles
2. Provider Strategy
3. Global Traffic and Edge Layer
4. Application Architecture Overview
5. Multi-Tenancy Architecture
6. Frontend Strategy
7. Backend Compute Design
8. API Gateway and Routing
9. Authentication and Authorization
10. Containerization and Runtime
11. Kubernetes Adoption Strategy
12. Database Architecture
13. Message Queues and Async Processing
14. Backup and Data Protection
15. Object Storage
16. Infrastructure as Code
17. Image Strategy
18. Secrets Management
19. CI/CD Pipeline
20. Security and DevSecOps
21. Observability
22. Scaling Phases
23. Disaster Recovery Plan
24. Cost Control Strategy
25. Operational Discipline
26. Environment Management
27. Compliance and Governance
28. Complete Tooling Inventory

---

## 1. Core Design Principles

These principles guide all architectural and operational decisions. They are non-negotiable and must be considered in every design choice.

### Data Integrity
Data integrity is non-negotiable. All data operations must be transactional, backed up continuously, and recoverable. Data loss is unacceptable under any circumstances.

### Disposable Compute
Compute resources are disposable. Any server, container, or service instance can be destroyed and recreated without data loss. Statelessness is mandatory for all application services.

### Reproducibility
Infrastructure must be reproducible, provider-agnostic, and designed for failure. All infrastructure is defined as code and can be recreated from scratch.

### Acceptable Downtime
Downtime is acceptable; data loss is not. The system is designed to recover from any failure, even if it requires manual intervention.

### Horizontal Scalability
Every system component must support horizontal scalability. Vertical scaling is a temporary measure only.

### Cost Efficiency
Every architectural decision must consider cost. Start small, scale only when necessary, and optimize continuously.

---

## 2. Provider Strategy

A multi-provider strategy balances cost efficiency with reliability and disaster recovery capabilities.

### 2.1 Primary Compute: Contabo VPS
Primary compute runs on Contabo VPS for cost efficiency. Contabo provides excellent price-to-performance ratios suitable for early to mid-scale operations. All production workloads run here initially.

### 2.2 Disaster Recovery: Google Cloud Platform
Disaster recovery infrastructure is pre-defined on Google Cloud Platform using Infrastructure as Code and kept offline (cold standby). GCP is chosen for its reliability, global presence, and excellent tooling. The DR environment is provisioned only during actual disasters or quarterly drills.

### 2.3 Control Plane: Cloudflare
Cloudflare is used as a neutral control plane for DNS, CDN, TLS, and traffic cutover. This decouples users from backend infrastructure and enables instant failover during disasters. Cloudflare provides a single point of control independent of compute providers.

---

## 3. Global Traffic and Edge Layer

Cloudflare provides the global edge layer that all client traffic passes through before reaching backend infrastructure.

### DNS Management
All DNS records are managed through Cloudflare. DNS changes propagate globally within minutes.

### CDN
Static assets and frontend applications are cached at Cloudflare's edge locations worldwide, reducing latency and backend load.

### Web Application Firewall (WAF)
Cloudflare WAF protects against common web vulnerabilities, SQL injection, XSS, and other attacks. Custom rules are configured per application.

### DDoS Mitigation
Automatic DDoS protection at layers 3, 4, and 7. Traffic is scrubbed before reaching origin servers.

### TLS Termination
SSL/TLS certificates are managed by Cloudflare. Automatic certificate renewal and support for modern TLS protocols.

### Traffic Switching
Instant traffic cutover between primary and DR environments via DNS changes or Cloudflare Workers. No backend changes required.

### Rate Limiting
Per-IP and per-user rate limiting to prevent abuse and ensure fair usage.

### Analytics
Traffic analytics, security events, and performance metrics are available through Cloudflare dashboard.

---

## 4. Application Architecture Overview

The system follows a layered architecture with clear separation of concerns and stateless application layers.

### 4.1 Architecture Layers

**Frontend Layer**
React applications (Customer, Vendor, Admin) served as static artifacts through CDN-backed object storage. No compute required for frontend hosting.

**API Gateway Layer**
Single entry point for all API requests. Handles routing, authentication, rate limiting, and request/response transformation.

**Backend API Layer**
Stateless NestJS containers providing RESTful and GraphQL APIs. Services are grouped by domain (customer, vendor, admin, shared).

**Background Workers**
Stateless NestJS containers processing async jobs, scheduled tasks, and event-driven workflows.

**Caching Layer**
Redis for session storage, API response caching, and distributed locks.

**Message Queue Layer**
Redis or dedicated message queue (RabbitMQ/CloudAMQP) for async job processing and event streaming.

**Stateful Core**
PostgreSQL database (primary + read replicas) and S3-compatible object storage. This is the only irreplaceable layer.

### 4.2 Application Components

The platform consists of three distinct frontend applications, each serving different user types:

**Customer Application**
React SPA for end customers. Features: product browsing, cart, checkout, order tracking, account management, reviews.

**Vendor Application**
React SPA for vendors/sellers. Features: product management, inventory, order management, analytics, payout management, store settings.

**Admin Application**
React SPA for platform administrators. Features: user management, vendor management, platform analytics, system configuration, moderation tools.

### 4.3 Backend Services Architecture

Backend services are organized into domain-specific modules, following NestJS best practices:

**Shared Services**
Common functionality: authentication, authorization, file uploads, notifications, email, SMS, payment processing.

**Customer Services**
Customer-specific APIs: account management, orders, wishlists, addresses, payment methods.

**Vendor Services**
Vendor-specific APIs: product CRUD, inventory management, order fulfillment, analytics, payouts.

**Admin Services**
Admin-specific APIs: user management, vendor onboarding, platform configuration, reporting, moderation.

**Public Services**
Public APIs: product catalog, search, categories, public vendor information.

---

## 5. Multi-Tenancy Architecture

The platform supports multiple vendors (tenants) with data isolation and tenant-specific customization capabilities.

### 5.1 Tenant Identification

Tenants are identified using one of the following methods, depending on the request context:

**Subdomain-based**
Each vendor has a unique subdomain (e.g., vendor1.example.com). Tenant ID is extracted from the Host header or subdomain.

**Path-based**
Tenant ID is included in the URL path (e.g., /api/v1/tenants/{tenantId}/products).

**Header-based**
Tenant ID is passed via custom HTTP header (X-Tenant-ID) for API requests.

**JWT Claims**
Tenant ID is embedded in JWT tokens after authentication, ensuring tenant context is maintained throughout the request lifecycle.

### 5.2 Data Isolation Strategy

Data isolation is implemented at multiple layers to ensure tenant data separation:

**Database Level**
Shared database with tenant_id column in all tenant-specific tables. Row-level security (RLS) policies in PostgreSQL ensure queries automatically filter by tenant_id. All queries must include tenant context.

**Application Level**
NestJS interceptors automatically inject tenant_id into all database queries. Tenant context is validated on every request. Middleware ensures tenant isolation before request reaches controllers.

**API Level**
API Gateway validates tenant access before routing requests. Rate limiting and quotas are enforced per tenant.

**Object Storage**
Tenant-specific prefixes or buckets in object storage. Access policies prevent cross-tenant data access.

### 5.3 Tenant Configuration

Each tenant can have custom configuration stored in a tenant_config table:

- Branding (logo, colors, domain)
- Feature flags (enabled/disabled features)
- Payment methods and gateways
- Shipping providers and rules
- Tax configuration
- Notification preferences
- API rate limits and quotas
- Custom fields and metadata

### 5.4 Tenant Onboarding

New tenant onboarding process:

1. Admin creates tenant record via admin application
2. Tenant configuration is initialized with defaults
3. Tenant-specific subdomain is configured in Cloudflare
4. Vendor user account is created and invitation email sent
5. Tenant data isolation is automatically enforced
6. Initial setup wizard guides vendor through configuration

---

## 6. Frontend Strategy

All React applications are built as static artifacts and served exclusively through CDN-backed object storage. No frontend traffic should hit backend servers directly.

### 6.1 Build Process

Each React application (customer, vendor, admin) is built independently:

1. Source code is built using npm/yarn build
2. Static artifacts (HTML, CSS, JS, assets) are generated
3. Build artifacts are uploaded to S3-compatible object storage
4. Cloudflare CDN caches and serves the static files
5. Each application has its own deployment pipeline

### 6.2 Environment Configuration

Frontend applications use environment variables injected at build time:

- API_BASE_URL - Backend API endpoint
- CDN_BASE_URL - CDN URL for static assets
- ENVIRONMENT - dev/staging/production
- SENTRY_DSN - Error tracking (optional)
- ANALYTICS_ID - Analytics tracking ID (optional)

### 6.3 Routing and SPA Support

React Router handles client-side routing. Cloudflare Workers or object storage configuration ensures all routes serve index.html for SPA support. 404 errors are handled client-side.

### 6.4 Benefits

- Drastically reduced compute cost (no web servers for frontend)
- Massive scale without architectural changes
- Global CDN distribution reduces latency
- Automatic caching and compression
- DDoS protection at edge
- Instant rollback by switching object storage versions

---

## 7. Backend Compute Design

Backend services are stateless NestJS containers running in Docker. Services are grouped into API services and background workers.

### 7.1 Statelessness Requirements

All backend services must be stateless:

- No local file storage (use object storage)
- No in-memory state (use Redis or database)
- No sticky sessions (use stateless JWT or Redis sessions)
- No local caching (use Redis or CDN)
- All configuration via environment variables
- Logs must be shipped to centralized logging

### 7.2 Service Types

**API Services**
Handle HTTP requests from frontend and external clients. Services are organized by domain (customer, vendor, admin, shared). Each service can scale independently.

**Background Workers**
Process async jobs, scheduled tasks, and event-driven workflows. Workers pull jobs from message queues and process them. Workers can scale based on queue depth.

**Scheduled Jobs**
Cron-like jobs for periodic tasks (data cleanup, report generation, backup verification). Run as separate containers or Kubernetes CronJobs.

### 7.3 Health Checks

All services expose health check endpoints (/health, /ready) for load balancer and orchestrator health monitoring. Health checks verify database connectivity, Redis connectivity, and service-specific dependencies.

---

## 8. API Gateway and Routing

A single API gateway provides unified entry point for all API requests, handling routing, authentication, rate limiting, and request transformation.

### 8.1 Gateway Technology

Technology options (choose one based on scale and requirements):

**Cloudflare Workers**
Serverless edge computing. Best for early stage. Handles routing, authentication, and basic transformations at the edge.

**Kong API Gateway**
Open-source API gateway. Supports plugins, rate limiting, authentication. Deploy as container or Kubernetes ingress.

**Traefik**
Modern reverse proxy and load balancer. Automatic service discovery. Good for Kubernetes environments.

**Nginx**
Traditional reverse proxy. Highly performant. Requires manual configuration.

### 8.2 Gateway Functions

**Request Routing**
Route requests to appropriate backend services based on path, method, and headers. Support for versioned APIs (/api/v1, /api/v2).

**Authentication**
Validate JWT tokens, API keys, or session cookies. Reject unauthenticated requests before reaching backend.

**Rate Limiting**
Per-IP, per-user, and per-tenant rate limiting. Configurable limits per endpoint. Return 429 Too Many Requests when limits exceeded.

**Request Transformation**
Add headers, modify request body, transform responses. Extract tenant ID from subdomain/header and inject into requests.

**CORS Handling**
Configure CORS policies for frontend applications. Support for multiple origins per environment.

**Request/Response Logging**
Log all API requests and responses for audit and debugging. Sensitive data is redacted.

**Error Handling**
Standardize error responses. Transform backend errors into consistent format. Handle timeout and circuit breaker patterns.

### 8.3 API Versioning

API versioning strategy:

- URL-based versioning: /api/v1/, /api/v2/
- Multiple versions supported simultaneously
- Deprecation policy: support old version for 6 months after new version release
- Version negotiation via Accept header (optional)

---

## 9. Authentication and Authorization

Comprehensive authentication and authorization system supporting multiple user types (customers, vendors, admins) with role-based access control.

### 9.1 Authentication Flow

Authentication uses JWT (JSON Web Tokens) with refresh token pattern:

**Login**
User submits credentials (email/password, OAuth, or SSO). Backend validates credentials and returns access token (short-lived, 15 minutes) and refresh token (long-lived, 7-30 days).

**Token Storage**
Access token stored in memory (React state). Refresh token stored in httpOnly cookie for security. Tokens include user ID, roles, tenant ID (if applicable).

**Token Refresh**
Frontend automatically refreshes access token using refresh token before expiration. Refresh endpoint validates refresh token and issues new access token.

**Logout**
Refresh token is invalidated in database. Access token remains valid until expiration (acceptable trade-off for stateless design).

### 9.2 User Types and Roles

**Customer**
End users purchasing products. Roles: customer (default). Permissions: browse products, manage cart, place orders, manage account.

**Vendor**
Sellers on the platform. Roles: vendor_owner, vendor_staff. Permissions: manage products, manage inventory, fulfill orders, view analytics (scoped to their tenant).

**Admin**
Platform administrators. Roles: super_admin, admin, moderator. Permissions: manage users, manage vendors, platform configuration, system-wide analytics.

### 9.3 Authorization Model

Role-Based Access Control (RBAC) with resource-level permissions:

- Permissions are checked at API gateway and application level
- NestJS guards enforce authorization on controllers and routes
- Tenant isolation ensures vendors can only access their own data
- Resource ownership is validated (e.g., users can only modify their own orders)
- Admin endpoints require specific admin roles
- API rate limits vary by user role

### 9.4 OAuth and SSO (Optional)

Support for OAuth providers (Google, Facebook, Apple) and SSO for enterprise customers. OAuth tokens are exchanged for platform JWT tokens. SSO uses SAML 2.0 or OIDC.

---

## 10. Containerization and Runtime

Docker is used universally across all environments. Docker Compose is used initially; Kubernetes is introduced gradually as scale increases.

### 10.1 Container Strategy

- All services are containerized using Docker
- Multi-stage builds minimize image size
- Images are stored in remote container registry (Docker Hub, GCR, or private registry)
- Images are tagged with version numbers and git commit SHA
- Base images are regularly updated for security patches

### 10.2 Docker Compose (Early Stage)

Docker Compose is used for orchestration at 100-10k users. Compose files define all services, networks, and volumes. Environment-specific compose files (docker-compose.prod.yml) override defaults.

### 10.3 Container Registry

Container images are stored in a registry independent of compute providers. Options: Docker Hub, Google Container Registry (GCR), AWS ECR, or self-hosted registry. Images are versioned and retained for rollback capability.

---

## 11. Kubernetes Adoption Strategy

Kubernetes is not used at 100 users. At approximately 10k�50k users, Kubernetes is introduced for workload orchestration, autoscaling, rolling deployments, and self-healing.

### 11.1 Kubernetes Options

**k3s**
Lightweight Kubernetes distribution. Suitable for VPS environments. Lower resource overhead than full Kubernetes. Good for 10k-100k users.

**Managed GKE**
Google Kubernetes Engine. Fully managed, auto-scaling, auto-upgrades. Recommended for 100k+ users or when moving to GCP.

**Self-managed K8s**
Full Kubernetes cluster. Maximum control but higher operational overhead. Only if team has strong Kubernetes expertise.

### 11.2 Kubernetes Features

- Horizontal Pod Autoscaling (HPA) based on CPU/memory/custom metrics
- Rolling deployments with zero downtime
- Self-healing (automatic pod restart on failure)
- Resource limits and requests for all containers
- ConfigMaps and Secrets for configuration management
- Ingress controllers for external traffic routing
- CronJobs for scheduled tasks

### 11.3 Migration Strategy

Gradual migration from Docker Compose to Kubernetes:

1. Start with stateless services (API services)
2. Migrate background workers next
3. Keep database and Redis on VPS initially (or use managed services)
4. Test thoroughly in staging before production migration
5. Maintain Docker Compose setup as fallback during transition

---

## 12. Database Architecture

PostgreSQL is the primary datastore. A single primary instance is used initially. As scale increases, read replicas are added.

### 12.1 Database Design

- Single primary PostgreSQL instance initially
- Row-level security (RLS) policies for tenant isolation
- Proper indexing strategy for query performance
- Foreign key constraints for data integrity
- Database migrations managed via TypeORM or similar
- Connection pooling mandatory (PgBouncer or application-level pooling)

### 12.2 Read Replicas

Read replicas are added as scale increases (typically at 100k+ users):

- Streaming replication from primary
- Application-level read/write splitting (read queries to replicas, writes to primary)
- Replica lag monitoring and alerting
- Automatic failover capability (manual or automated)

### 12.3 Database Migrations

Database schema changes are managed through version-controlled migrations:

- Migrations are code (TypeORM migrations, Flyway, or similar)
- Migrations run automatically in CI/CD pipeline
- Backward-compatible migrations preferred (additive changes)
- Breaking changes require coordination and downtime window
- Migration rollback procedures are tested
- Database schema is versioned and documented

### 12.4 Connection Pooling

Connection pooling is mandatory to prevent connection exhaustion. Use PgBouncer in transaction pooling mode or application-level connection pools (NestJS TypeORM connection pool). Pool size should be tuned based on concurrent request patterns.

### 12.5 Database Sharding (Future)

At 1M+ users, consider database sharding strategies:

- Shard by tenant_id (each tenant on separate database)
- Shard by geographic region
- Use PostgreSQL extensions (Citus) for automatic sharding
- Application-level sharding with routing logic

---

## 13. Message Queues and Async Processing

Asynchronous job processing is essential for scalability and user experience. Background jobs handle email sending, image processing, report generation, and other time-consuming tasks.

### 13.1 Queue Technology

**Redis (Bull/BullMQ)**
Lightweight, suitable for early stage. Uses Redis as queue backend. Good for 100-100k users. Simple setup and good performance.

**RabbitMQ**
Dedicated message broker. More features (routing, exchanges, dead letter queues). Better for complex workflows. Suitable for 100k+ users.

**CloudAMQP**
Managed RabbitMQ service. Reduces operational overhead. Good alternative to self-hosted RabbitMQ.

### 13.2 Job Types

**Email Jobs**
Send transactional emails (order confirmations, password resets, notifications). Retry on failure with exponential backoff.

**Image Processing**
Resize, optimize, and generate thumbnails for product images. Process vendor uploads.

**Report Generation**
Generate analytics reports, export data. Long-running jobs that run asynchronously.

**Data Synchronization**
Sync data between systems, update search indexes, cache warming.

**Scheduled Tasks**
Periodic jobs (daily reports, cleanup tasks, data archiving).

### 13.3 Queue Management

- Job priorities (high, normal, low)
- Retry logic with exponential backoff
- Dead letter queues for failed jobs
- Job timeouts and cancellation
- Queue monitoring and alerting
- Worker scaling based on queue depth

---

## 14. Backup and Data Protection

Continuous Write-Ahead Log (WAL) archiving is enabled to off-provider object storage. Daily full backups are also taken. Backups are versioned, encrypted, and stored outside Contabo.

### 14.1 Backup Strategy

**WAL Archiving**
Continuous archiving of PostgreSQL Write-Ahead Logs. Enables point-in-time recovery (PITR). WAL files are streamed to S3-compatible storage immediately after creation.

**Full Backups**
Daily full database dumps using pg_dump or pg_basebackup. Compressed and encrypted before upload to object storage.

**Incremental Backups**
Weekly incremental backups to reduce storage costs. Combined with WAL archiving for complete recovery.

### 14.2 Backup Storage

Backups are stored in S3-compatible object storage (separate from application object storage):

- Versioned buckets for backup retention
- Encryption at rest (AES-256)
- Lifecycle policies (move to cheaper storage after 30 days, delete after 1 year)
- Cross-region replication for disaster recovery
- Backup storage is in different provider/region than primary database

### 14.3 Backup Verification

Backup restoration is tested regularly:

- Monthly automated restore tests to staging environment
- Verify backup integrity and completeness
- Document restoration procedures
- Test point-in-time recovery scenarios
- Measure and report recovery time objectives (RTO)

### 14.4 Retention Policy

Backup retention:

- Daily backups: 30 days
- Weekly backups: 12 weeks
- Monthly backups: 12 months
- WAL archives: 7 days (or until next full backup verified)

---

## 15. Object Storage

User uploads and static assets are stored in S3-compatible object storage. No user data is stored on VPS disks.

### 15.1 Object Storage Usage

**Product Images**
Vendor-uploaded product images. Multiple sizes (thumbnail, medium, large). CDN-cached for fast delivery.

**User Avatars**
Customer and vendor profile pictures.

**Documents**
Vendor documents (business licenses, tax forms), order invoices, reports.

**Frontend Assets**
Built React applications served via CDN.

**Backups**
Database backups and WAL archives (separate bucket).

### 15.2 Storage Organization

Objects are organized with tenant-specific prefixes:

- s3://bucket/tenants/{tenantId}/products/{imageId}
- s3://bucket/tenants/{tenantId}/documents/{docId}
- s3://bucket/users/{userId}/avatar.jpg
- s3://bucket/frontend/{app}/{version}/
- s3://backups/database/{date}/

### 15.3 Access Control

Object storage access is controlled via:

- IAM policies restrict access by tenant
- Pre-signed URLs for temporary access (e.g., file downloads)
- Public read access for product images (CDN-cached)
- Private access for sensitive documents
- Versioning enabled for critical data

---

## 16. Infrastructure as Code

Terraform defines all infrastructure across providers: networking, firewalls, VM sizes, disks, load balancers, and Kubernetes clusters. No infrastructure is created manually in production.

### 16.1 Terraform Structure

Terraform code is organized by provider and environment:

- terraform/contabo/ - Contabo VPS infrastructure
- terraform/gcp/ - GCP disaster recovery infrastructure
- terraform/cloudflare/ - Cloudflare DNS and configuration
- terraform/modules/ - Reusable modules (database, compute, networking)
- terraform/environments/ - Environment-specific configurations (dev, staging, prod)

### 16.2 Infrastructure Components

All infrastructure is defined in Terraform:

- Virtual machines and compute instances
- Networking (VPCs, subnets, security groups)
- Firewall rules and security groups
- Load balancers
- Kubernetes clusters (when applicable)
- Object storage buckets
- DNS records (via Cloudflare provider)
- SSL certificates

### 16.3 Terraform Workflow

Infrastructure changes follow this workflow:

1. Changes are made in feature branches
2. Terraform plan is reviewed in pull request
3. Plan output is reviewed for safety
4. After approval, terraform apply is run in CI/CD
5. State is stored in remote backend (S3, GCS, or Terraform Cloud)
6. State locking prevents concurrent modifications

---

## 17. Image Strategy

Golden VM images are used to accelerate provisioning. Images include OS hardening, Docker runtime, logging, and monitoring agents.

### 17.1 Image Contents

Golden images include:

- Base OS (Ubuntu LTS or similar) with security updates
- Docker runtime and Docker Compose
- Monitoring agents (Prometheus node exporter, logging agent)
- Security hardening (fail2ban, UFW firewall, SSH key-only access)
- System utilities and common tools
- Pre-configured timezone and locale

### 17.2 Image Build Process

Images are built using Packer or similar tools:

- Images are built from base OS
- All packages and configurations are applied
- Images are tested before use
- Images are versioned and stored in provider image registry
- Images are rebuilt monthly with security updates

---

## 18. Secrets Management

Secrets are never hardcoded. Encrypted environment files or a secrets manager is used. Secrets are backed up securely and restored before services are started during recovery.

### 18.1 Secrets Storage

Secrets management options (choose based on scale):

**Encrypted Environment Files**
Secrets stored in encrypted files (ansible-vault, sops) version-controlled in Git. Decrypted at deployment time. Suitable for early stage.

**HashiCorp Vault**
Dedicated secrets management system. Dynamic secrets, secret rotation, audit logging. Suitable for 10k+ users.

**Cloud Provider Secrets Manager**
AWS Secrets Manager, GCP Secret Manager, or Azure Key Vault. Managed service, automatic rotation support. Good for cloud-native deployments.

### 18.2 Secret Types

Secrets that must be managed:

- Database credentials
- API keys (payment gateways, email services, etc.)
- JWT signing keys
- OAuth client secrets
- Object storage access keys
- Encryption keys
- Third-party service API keys

### 18.3 Secret Rotation

Secrets should be rotated regularly:

- Database passwords: every 90 days
- API keys: every 180 days or when compromised
- JWT signing keys: every 365 days (with key versioning)
- Automated rotation where possible
- Manual rotation procedures documented

---

## 19. CI/CD Pipeline

CI pipelines build and test container images. CD pipelines deploy via Docker Compose or Kubernetes. Infrastructure changes are reviewed and applied via Terraform.

### 19.1 CI Pipeline (Continuous Integration)

On every commit to main/develop branch:

1. Run linters and code quality checks
2. Run unit tests
3. Run integration tests
4. Build Docker images
5. Scan images for vulnerabilities
6. Push images to container registry (if tests pass)
7. Generate test coverage reports

### 19.2 CD Pipeline (Continuous Deployment)

Deployment strategies:

**Blue-Green Deployment**
Deploy new version alongside old version. Switch traffic after verification. Instant rollback by switching back. Zero downtime.

**Rolling Deployment**
Gradually replace old instances with new ones. Kubernetes supports this natively. Some instances run old version during transition.

**Canary Deployment**
Deploy new version to small percentage of traffic. Monitor metrics. Gradually increase if healthy. Rollback if issues detected.

### 19.3 Deployment Environments

Deployment flow:

- Development: Auto-deploy on commit to develop branch
- Staging: Auto-deploy on merge to main (or manual trigger)
- Production: Manual approval required, deploy via tagged release

### 19.4 Rollback Procedures

Rollback procedures must be tested and documented:

- Application rollback: Deploy previous container image version
- Database rollback: Run migration rollback scripts (if applicable)
- Infrastructure rollback: Revert Terraform changes
- Frontend rollback: Switch object storage version in CDN
- Rollback decision criteria and approval process documented

---

## 20. Security and DevSecOps

Security is integrated into every stage of development and operations. Firewall rules are strict. SSH key-only access is enforced. Fail2Ban is enabled. Containers are scanned for vulnerabilities.

### 20.1 Network Security

**Firewall Rules**
UFW or cloud provider firewalls. Only necessary ports open (80, 443, SSH). Database ports only accessible from application servers. Principle of least privilege.

**DDoS Protection**
Cloudflare provides DDoS mitigation at edge. Additional protection at infrastructure level if needed.

**VPN Access**
Admin access to infrastructure via VPN or bastion host. No direct SSH from internet to production servers.

### 20.2 Application Security

- Input validation and sanitization on all user inputs
- SQL injection prevention (parameterized queries, ORM)
- XSS prevention (React automatically escapes, but validate)
- CSRF protection (same-site cookies, CSRF tokens)
- Rate limiting at API gateway and application level
- Security headers (HSTS, CSP, X-Frame-Options)
- Regular dependency updates and vulnerability scanning

### 20.3 Container Security

- Container images scanned for vulnerabilities (Trivy, Clair, Snyk)
- Non-root user in containers
- Minimal base images (Alpine Linux preferred)
- Secrets never in container images
- Regular base image updates

### 20.4 Security Monitoring

Security events are monitored and alerted:

- Failed login attempts
- Unusual API access patterns
- Container vulnerability alerts
- Infrastructure security group changes
- SSL certificate expiration warnings

---

## 21. Observability

Metrics, logs, and alerts are mandatory. Prometheus and Grafana are used for metrics. Centralized logging is enabled. Uptime monitoring alerts on service degradation.

### 21.1 Metrics (Prometheus + Grafana)

Metrics collected:

- Application metrics (request rate, latency, error rate)
- Business metrics (orders per minute, revenue, active users)
- Infrastructure metrics (CPU, memory, disk, network)
- Database metrics (connections, query performance, replication lag)
- Cache metrics (hit rate, evictions, memory usage)

### 21.2 Logging

Centralized logging stack:

**ELK Stack**
Elasticsearch, Logstash, Kibana. Full-featured but resource-intensive.

**Loki + Grafana**
Lightweight, Prometheus-like for logs. Good for containerized environments.

**Cloud Logging**
GCP Cloud Logging, AWS CloudWatch. Managed service, good for cloud-native.

### 21.3 Alerting

Alerting rules configured in Prometheus Alertmanager or Grafana:

- Service downtime (HTTP 5xx errors > threshold)
- High latency (p95 latency > threshold)
- Database connection pool exhaustion
- Disk space low
- Backup failures
- SSL certificate expiration (30 days warning)

### 21.4 Uptime Monitoring

External uptime monitoring (UptimeRobot, Pingdom, or similar) monitors critical endpoints from multiple geographic locations. Alerts on service unavailability.

---

## 22. Scaling Phases

The architecture scales through distinct phases as user base grows. Each phase introduces new components and optimizations.

### Phase 1: 100-1k Users

- Single VPS with all services in Docker Compose
- Single PostgreSQL instance
- Redis for caching and sessions
- All frontends served via CDN
- Manual scaling (vertical only)

### Phase 2: 10k Users

- Multiple API server nodes (load balanced)
- Redis introduced for caching and queues
- Connection pooling (PgBouncer)
- Basic monitoring (Prometheus + Grafana)
- Automated deployments

### Phase 3: 100k Users

- PostgreSQL read replicas
- Kubernetes introduced (k3s or managed)
- Dedicated worker nodes
- Advanced caching strategies
- Database query optimization
- CDN optimization

### Phase 4: 1M Users

- Multi-node Kubernetes cluster
- Aggressive caching (Redis cluster)
- Database sharding considerations
- Multi-region deployment (optional)
- Advanced monitoring and APM
- Auto-scaling based on metrics

---

## 23. Disaster Recovery Plan

In the event of Contabo failure: traffic is frozen via Cloudflare, infrastructure is provisioned on GCP using Terraform, database is restored from backups, services are deployed, and traffic is switched. Target recovery time is 30�90 minutes.

### 23.1 Recovery Time Objectives (RTO)

Target recovery times:

- Infrastructure provisioning: 15-30 minutes
- Database restoration: 20-40 minutes
- Service deployment: 10-20 minutes
- Total RTO: 30-90 minutes

### 23.2 Recovery Point Objectives (RPO)

Maximum acceptable data loss:

With continuous WAL archiving, RPO is near-zero (minutes). Worst case scenario: data since last WAL archive (typically < 5 minutes).

### 23.3 Disaster Recovery Steps

Step-by-step recovery procedure:

**Detection**
Monitor detects Contabo outage. Alert triggered to on-call engineer.

**Traffic Freeze**
Cloudflare traffic is frozen (maintenance mode) or routed to static maintenance page. Users see maintenance message.

**Infrastructure Provisioning**
Run terraform apply in GCP to provision DR infrastructure. This includes: VMs, networking, load balancers, Kubernetes cluster (if applicable).

**Database Restoration**
Restore latest database backup to GCP PostgreSQL instance. Apply WAL archives for point-in-time recovery if needed.

**Secrets Restoration**
Restore secrets from backup to GCP secrets manager or encrypted files.

**Service Deployment**
Deploy container images to GCP infrastructure. Verify health checks pass.

**Traffic Switch**
Update Cloudflare DNS to point to GCP infrastructure. Gradually enable traffic (canary deployment if possible).

**Verification**
Verify all services are operational. Monitor metrics and logs. Notify stakeholders of recovery completion.

### 23.4 DR Drills

Disaster recovery drills are conducted quarterly:

1. Schedule drill during low-traffic period
2. Follow full DR procedure in staging environment
3. Measure actual RTO and compare to targets
4. Document issues and improvements
5. Update DR runbook based on learnings

---

## 24. Cost Control Strategy

Costs are minimized by starting small, using VPS instead of managed services, heavy CDN usage, and cold standby DR. Services scale horizontally only when required.

### 24.1 Cost Optimization Principles

- Start with minimal infrastructure, scale only when needed
- Use VPS instead of managed services (higher operational overhead but lower cost)
- Leverage CDN heavily to reduce compute costs
- Cold standby DR (no cost until disaster)
- Right-size resources (monitor and adjust)
- Use reserved instances or committed use discounts when predictable
- Automate cost monitoring and alerting

### 24.2 Cost Monitoring

Cost monitoring and allocation:

- Track costs by service and environment
- Set budget alerts (monthly and annual)
- Cost allocation by tenant (for multi-tenant billing)
- Regular cost reviews and optimization
- Identify and eliminate unused resources

### 24.3 Cost Breakdown (Estimated)

Typical monthly costs at different scales:

- 100-1k users: $50-100/month (VPS, domain, CDN)
- 10k users: $200-500/month (multiple VPS, database, monitoring)
- 100k users: $1,000-3,000/month (Kubernetes cluster, read replicas, enhanced monitoring)
- 1M users: $5,000-15,000/month (multi-node cluster, sharding, advanced infrastructure)

---

## 25. Operational Discipline

Regular disaster recovery drills are mandatory. Backups are tested monthly. Infrastructure changes are reviewed. Documentation is kept up to date.

### 25.1 Operational Procedures

**Disaster Recovery Drills**
Quarterly DR drills in staging environment. Full procedure execution and timing measurement.

**Backup Testing**
Monthly automated backup restoration tests. Verify data integrity and completeness.

**Infrastructure Reviews**
All infrastructure changes reviewed in pull requests. Terraform plans reviewed before application.

**Documentation**
Architecture diagrams, runbooks, and procedures kept up to date. Documentation reviewed quarterly.

**Security Audits**
Quarterly security reviews. Dependency updates, vulnerability scans, access reviews.

### 25.2 On-Call Procedures

On-call rotation and procedures:

- 24/7 on-call rotation for production incidents
- Escalation procedures documented
- Incident response runbooks for common scenarios
- Post-incident reviews and action items
- On-call handoff procedures

---

## 26. Environment Management

Clear separation between development, staging, and production environments ensures safe testing and deployment.

### 26.1 Environment Types

**Development**
Local development on developer machines. Docker Compose for local services. May use shared development database.

**Staging**
Production-like environment for testing. Smaller scale but same architecture. Used for integration testing and pre-production validation.

**Production**
Live customer-facing environment. Highest availability and monitoring. Changes require approval and careful rollout.

### 26.2 Environment Configuration

Each environment has separate configuration:

- Separate infrastructure (Terraform workspaces or directories)
- Separate databases (or database with environment prefix)
- Separate object storage buckets
- Separate secrets and API keys
- Environment-specific feature flags
- Different log levels (debug in dev, info in prod)

### 26.3 Promotion Process

Code promotion flow:

- Develop ? Staging: Automatic on merge to main
- Staging ? Production: Manual approval, tagged release
- Database migrations: Tested in staging first, then production
- Feature flags: Enabled in staging, then gradually in production

---

## 27. Compliance and Governance

Compliance requirements and governance practices ensure legal and regulatory adherence.

### 27.1 Data Privacy

GDPR and privacy compliance:

- User data encryption at rest and in transit
- Right to access: Users can export their data
- Right to deletion: Users can request data deletion
- Data processing logs and audit trails
- Privacy policy and terms of service
- Cookie consent management (if applicable)

### 27.2 Audit Logging

Comprehensive audit logging:

- All API requests logged with user ID, IP, timestamp
- Administrative actions logged (user creation, permission changes)
- Data access logs (who accessed what data)
- Infrastructure changes logged (Terraform apply, config changes)
- Logs retained for compliance period (typically 1-7 years)

### 27.3 Data Residency

Data residency considerations:

- Primary data storage location documented
- Backup storage location documented
- CDN edge locations (may cache data globally)
- Compliance with regional data protection laws
- Data transfer agreements if using multiple regions

---

## 28. Complete Tooling Inventory

Comprehensive list of all tools and technologies used in the platform.

### Edge and CDN
- Cloudflare: DNS, CDN, WAF, TLS, DDoS protection
- Cloudflare Workers: Edge computing and routing (optional)

### Compute Providers
- Contabo VPS: Primary compute
- Google Cloud Platform: Disaster recovery

### Containerization
- Docker: Container runtime
- Docker Compose: Early-stage orchestration
- Kubernetes (k3s/GKE): Mid-to-large scale orchestration

### Infrastructure as Code
- Terraform: Infrastructure provisioning
- Packer: Golden image creation (optional)

### Databases
- PostgreSQL: Primary database
- Redis: Cache, sessions, queues

### Storage
- S3-compatible Object Storage: Static assets and backups
- Local storage: Ephemeral only (no persistent data)

### Monitoring and Observability
- Prometheus: Metrics collection
- Grafana: Metrics visualization and dashboards
- ELK Stack / Loki: Centralized logging
- Uptime monitoring: External service (UptimeRobot, Pingdom)

### CI/CD
- Git-based CI/CD: GitHub Actions, GitLab CI, or Jenkins
- Container Registry: Docker Hub, GCR, or private registry

### Security
- Fail2Ban: Intrusion prevention
- UFW / Cloud Firewalls: Network security
- Container scanning: Trivy, Clair, or Snyk
- Secrets management: Vault, encrypted files, or cloud secrets manager

### Development Tools
- Git: Version control
- TypeORM / Prisma: Database ORM and migrations
- NestJS: Backend framework
- React: Frontend framework

---

## Conclusion

This blueprint provides a comprehensive foundation for building and operating a scalable, cost-effective, and resilient multi-tenant B2 Shopping platform. The architecture is designed to grow from 100 users to 1 million users with minimal architectural changes, prioritizing data integrity, cost efficiency, and operational simplicity.

Regular review and updates of this blueprint ensure it remains aligned with business needs and technological best practices. All implementations should follow the principles and guidelines outlined in this document.

---

*End of Document*
