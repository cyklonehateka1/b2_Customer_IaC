# Contabo snapshot

Creates a snapshot of the VPS via Contabo API. Run after VPS is set up.

- Contabo API credentials, VPS instance ID, jq
- cp terraform.tfvars.example terraform.tfvars, set client id/secret, instance_id, snapshot_name
- terraform init && terraform apply
- Dashboard → Snapshots for status

High-Performance VPS only. 30-day retention. Not downloadable. API: POST /v1/compute/instances/{instanceId}/snapshots
