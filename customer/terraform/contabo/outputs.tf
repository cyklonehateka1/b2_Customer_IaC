output "vps_host" {
  value = var.vps_host
}

output "ssh_connection" {
  value = "ssh -i ${var.ssh_private_key_path} ${var.ssh_user}@${var.vps_host}"
}

output "app_directory" {
  value = "/opt/${var.app_name}"
}

output "environment" {
  value = var.environment
}
