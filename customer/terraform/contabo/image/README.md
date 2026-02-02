# Create Image/Snapshot from Existing VPS

Creates a Contabo snapshot (image) from your **existing** VPS that already has deployments on it. Use this to create a golden image for DR or scaling.

## When to Use

- After your VPS is fully set up and running (Docker, apps, configs)
- Before major changes (so you can revert)
- To clone the same setup to another instance
- For disaster recovery (restore from snapshot)

## Prerequisites

1. **Contabo API credentials** (https://my.contabo.com/api)
2. **Instance ID** of your VPS:
   - Contabo dashboard → Your VPS → Details → Instance ID
   - Or: `GET https://api.contabo.com/v1/compute/instances` (with auth)
3. **jq** installed locally: `apt install jq` or `brew install jq`

## Usage

1. Copy example variables:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Edit `terraform.tfvars`:
   - Set Contabo client ID and secret
   - Set your VPS **instance_id**
   - Set snapshot name

3. Create snapshot:
   ```bash
   terraform init
   terraform apply
   ```

4. Check Contabo dashboard → Snapshots for status.

## Contabo Notes

- Snapshots are available for **High-Performance VPS** series; check your plan.
- Snapshots may be **automatically deleted after 30 days** (Contabo policy).
- You cannot download snapshots; use them only within Contabo (restore or create new instance from snapshot).

## API Reference

- Contabo API: https://api.contabo.com/
- Snapshot endpoint: `POST /v1/compute/instances/{instanceId}/snapshots`
