resource "null_resource" "create_snapshot" {
  triggers = {
    instance_id   = var.instance_id
    snapshot_name = var.snapshot_name
    run_timestamp = timestamp()
  }

  provisioner "local-exec" {
    command = "bash ${path.module}/create_snapshot.sh"
    environment = {
      CONTABO_CLIENT_ID     = var.contabo_client_id
      CONTABO_CLIENT_SECRET = var.contabo_client_secret
      CONTABO_INSTANCE_ID   = var.instance_id
      SNAPSHOT_NAME         = var.snapshot_name
      SNAPSHOT_DESCRIPTION  = var.snapshot_description
    }
  }
}

output "snapshot_triggered" {
  value = var.instance_id
}

output "snapshot_name" {
  value = var.snapshot_name
}
