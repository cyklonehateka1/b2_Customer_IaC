# VPS Setup Walkthrough

Step-by-step for a brand-new Contabo VPS you haven’t logged into yet: what runs, what to replace, how it compares to common practice and to AWS.

---

## 1. Prerequisites (before Terraform)

### 1.1 Get SSH access from Contabo

When you buy the VPS, Contabo gives you:

- **IP address** (e.g. `123.45.67.89`)
- **Root password** (or instructions to set one)
- Sometimes an **SSH key** you can download

You need to be able to SSH in as `root` before Terraform can run. Two ways:

**Option A – Password (first time only)**  
Use the root password from the Contabo email/dashboard to log in once. Then add your own SSH key and (optionally) turn off password login. Our script can turn off password auth later.

**Option B – Add your key in Contabo dashboard**  
If Contabo lets you paste a public key when creating the VPS (or in the control panel), add it there. Then you can use that key from the start.

**Create a key if you don’t have one:**

```bash
ssh-keygen -t ed25519 -C "contabo-vps" -f ~/.ssh/contabo_vps
```

Use `~/.ssh/contabo_vps` (private) and `~/.ssh/contabo_vps.pub` (public).  
`vps_host` = the VPS IP.  
`ssh_private_key_path` = path to the **private** key (e.g. `~/.ssh/contabo_vps`).

### 1.2 First login (optional but recommended)

Confirm you can reach the box:

```bash
ssh root@YOUR_VPS_IP
# enter password if key not set yet
exit
```

If this works, Terraform will be able to connect.

---

## 2. What runs what (flow)

High level:

1. **You** run Terraform on your laptop (or CI).
2. **Terraform** SSH’s into the VPS and:
   - uploads `setup.sh`
   - runs `setup.sh` with env vars
3. **setup.sh** runs **on the VPS** and installs/configures everything.

So:

- **Terraform** = “orchestrator”: connect, upload script, run it, no provisioning (we assume the VPS already exists).
- **setup.sh** = “configuration”: all the actual installs and config (packages, Docker, firewall, etc.).

```
┌─────────────────────────────────────────────────────────────────┐
│  Your machine                                                    │
│                                                                  │
│  1. terraform apply                                              │
│       │                                                          │
│       ├── Read variables (vps_host, ssh_private_key_path, …)     │
│       ├── Open SSH to vps_host as ssh_user with private_key      │
│       ├── provisioner "file"  →  copy setup.sh to /tmp/setup.sh  │
│       └── provisioner "remote-exec"  →  run /tmp/setup.sh on VPS │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
                              │
                              │ SSH
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  VPS (Contabo)                                                   │
│                                                                  │
│  2. /tmp/setup.sh runs (with ENVIRONMENT, APP_NAME, … from        │
│     Terraform inline env vars)                                   │
│       │                                                          │
│       ├── apt update/upgrade                                     │
│       ├── install packages (curl, ufw, fail2ban, jq, …)           │
│       ├── install Docker + Docker Compose plugin                 │
│       ├── UFW: allow 22, 80, 443; 5432/6379 from localhost only   │
│       ├── Fail2Ban for SSH                                       │
│       ├── optional: disable SSH password auth                    │
│       ├── timezone                                               │
│       ├── /opt/<app_name>/{config,logs,backups,data}             │
│       ├── placeholder docker-compose.yml                         │
│       ├── optional: Prometheus node_exporter                     │
│       └── sysctl tuning                                          │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

So: **Terraform** = “run this script on that host”; **setup.sh** = the script. No magic, no Contabo provider here—just SSH + file + remote-exec.

---

## 3. Values you must replace

These are the ones you **have** to set; the rest have defaults.

### 3.1 Required (no defaults)

| Variable | Where | Example | Meaning |
|----------|--------|---------|---------|
| `vps_host` | `terraform.tfvars` | `"123.45.67.89"` or `"vps.example.com"` | IP or hostname of your Contabo VPS. |
| `ssh_private_key_path` | `terraform.tfvars` | `"~/.ssh/contabo_vps"` or `"/home/you/.ssh/id_ed25519"` | **Absolute** or **tilde-expanded** path to the **private** key file Terraform will use to SSH. |

So in practice you only **must** replace:

- `vps_host` → your VPS IP (or hostname).
- `ssh_private_key_path` → path to the private key that can log in as `root@vps_host`.

### 3.2 Optional (have defaults)

| Variable | Default | Meaning |
|----------|---------|---------|
| `ssh_user` | `"root"` | User for SSH. |
| `ssh_port` | `22` | SSH port. |
| `environment` | `"production"` | Label; used in logs and paths. |
| `app_name` | `"b2-shopping"` | Base name for `/opt/<app_name>/` (B2 Shopping). |
| `timezone` | `"UTC"` | `timedatectl set-timezone`. |
| `enable_node_exporter` | `true` | Install Prometheus node_exporter on 9100. |
| `disable_password_auth` | `true` | Set `PasswordAuthentication no` for SSH. |

You can leave these as-is or override in `terraform.tfvars` if you want different behaviour.

### 3.3 Where to put your values

**Option A – `terraform.tfvars` (recommended)**  
Copy the example and edit:

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars: set vps_host and ssh_private_key_path at least
```

**Option B – CLI**  
```bash
terraform apply -var="vps_host=123.45.67.89" -var="ssh_private_key_path=$HOME/.ssh/contabo_vps"
```

**Option C – Environment variables**  
Terraform reads `TF_VAR_<name>`:

```bash
export TF_VAR_vps_host=123.45.67.89
export TF_VAR_ssh_private_key_path=~/.ssh/contabo_vps
terraform apply
```

So: the **only values you’re “supposed to replace”** for a minimal run are **`vps_host`** and **`ssh_private_key_path`**. Everything else is optional tuning.

---

## 4. Industry practice vs what we’re doing

### 4.1 Common split of responsibilities

- **Terraform** (and similar: Pulumi, OpenTofu): **provision** infrastructure (create servers, networks, load balancers). “What exists.”
- **Ansible / Chef / Puppet / Salt**: **configure** that infrastructure (install packages, users, config files). “What’s installed and how it’s set.”

So the “industry standard” split is:

- Terraform (or cloud API) → create the VPS.
- Ansible (or another config tool) → run the equivalent of our `setup.sh` (declarative “ensure these packages and configs exist”) instead of a single imperative shell script.

### 4.2 What we’re doing instead

- We’re **not** creating the VPS with Terraform (you already bought it).
- We’re using Terraform only to **drive** configuration: SSH + upload script + run script.
- The “configuration” is one **shell script** (`setup.sh`), not Ansible/Chef.

So:

- **Industry standard:** Terraform for provision, Ansible (or similar) for config.
- **Our approach:** Terraform as a runner for a single shell script that does all config.

It works and is understandable, but it’s not the usual “Terraform + Ansible” pattern. It’s a pragmatic choice for one VPS and one script.

### 4.3 Why shell and not “like AWS”?

On **AWS** you’d often see:

- **EC2:** Terraform creates the instance and passes **user_data**. That user_data is **also a script** (Bash, cloud-init, etc.) that runs on first boot. So AWS still uses “scripting” for initial setup; the difference is the script is attached to the instance at creation.
- **Managed services:** For DB/cache you’d use RDS, ElastiCache, etc. No shell script to install PostgreSQL/Redis—AWS runs them. So “less shell” on AWS is mostly because more is managed, not because they don’t use scripts for OS/agent setup.

On a **bare VPS** (Contabo, DigitalOcean, etc.):

- There is no “managed PostgreSQL” or “managed Redis” from the provider.
- You either:
  - **Script it** (what we do: one Bash script), or
  - **Use a config manager** (Ansible playbooks, etc.) that still run commands/scripts under the hood.

So:

- **We rely on shell scripting** because we’re configuring a single, unmanaged Linux box. That’s normal for this kind of target.
- **AWS looks different** mainly because more is managed (RDS, etc.) and because “first boot” config is done via user_data (still a script). If you ran a bare EC2 and installed Postgres/Redis yourself, you’d also use a script or Ansible.

If you want to move closer to “industry standard” later, the same steps in `setup.sh` can be rewritten as Ansible tasks; Terraform would then only need to hand over the host (or you run Ansible separately). The current design is “minimal and works” rather than “textbook Terraform + Ansible.”

---

## 5. Step-by-step: first-time setup

Do this once for a VPS you’ve never used.

### Step 1 – Get VPS details

From Contabo:

- VPS **IP**
- **Root password** (or ability to add your SSH key in the panel)

### Step 2 – Ensure SSH access

- If you use a key: have the key pair (e.g. `~/.ssh/contabo_vps`). Add the public key to the VPS (Contabo panel or one-time password login).
- Test: `ssh root@YOUR_VPS_IP` (with key or password). If that works, Terraform can connect.

### Step 3 – Prepare Terraform

```bash
cd customer/terraform/contabo
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

- Set `vps_host` = your VPS IP (or hostname).
- Set `ssh_private_key_path` = path to the **private** key (e.g. `~/.ssh/contabo_vps`).
- Adjust any optional variables if you want (see table above).

### Step 4 – Run Terraform

```bash
terraform init
terraform plan   # optional: see what it will do
terraform apply  # type yes when prompted
```

Terraform will:

1. Connect to `vps_host` as `ssh_user` with `ssh_private_key_path`.
2. Upload `setup.sh` to `/tmp/setup.sh`.
3. Run it with the env vars (ENVIRONMENT, APP_NAME, TIMEZONE, SSH_PORT, etc.).
4. Delete `/tmp/setup.sh` when done.

If anything fails, read the error (e.g. “connection refused” → SSH/port; “permission denied” → key/user).

### Step 5 – Verify on the VPS

```bash
ssh -i /path/to/your/key root@YOUR_VPS_IP
docker --version
docker compose version
ls /opt/b2-shopping/
cat /opt/b2-shopping/config/setup-complete
exit
```

After that, the VPS is “set” and you can deploy your app (e.g. put your real `docker-compose.yml` in `/opt/b2-shopping/` and run `docker compose up -d`).

---

## 6. Summary

- **What runs what:** Terraform (on your machine) SSHs to the VPS and runs `setup.sh` on it. The script does all install and config.
- **Values to replace:** Only **`vps_host`** and **`ssh_private_key_path`** are required; the rest are optional.
- **Industry standard:** Usually Terraform for provisioning and Ansible (or similar) for config. We’re using Terraform only to run one shell script—simpler but not the classic split.
- **Shell vs AWS:** We rely on shell because the target is one unmanaged VPS. AWS uses scripts too (user_data); it looks different because more services are managed (RDS, etc.). For a single Contabo VPS, a single setup script is a normal and acceptable approach.

If you tell me your exact Contabo flow (e.g. “I only have root password, no key yet”), we can adapt the steps (e.g. first login with password, add key, then run Terraform).
