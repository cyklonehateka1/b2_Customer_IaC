locals {
  setup_script_hash = filebase64sha256("${path.module}/setup.sh")
}

resource "null_resource" "vps_setup" {
  triggers = {
    script_hash = local.setup_script_hash
    vps_host   = var.vps_host
    environment = var.environment
  }

  connection {
    type        = "ssh"
    host        = var.vps_host
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    port        = var.ssh_port
    timeout     = "5m"
  }

  provisioner "file" {
    source      = "${path.module}/setup.sh"
    destination = "/tmp/setup.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/setup.sh",
      "ENVIRONMENT='${var.environment}' APP_NAME='${var.app_name}' TIMEZONE='${var.timezone}' SSH_PORT='${var.ssh_port}' ENABLE_NODE_EXPORTER='${var.enable_node_exporter}' DISABLE_PASSWORD_AUTH='${var.disable_password_auth}' /tmp/setup.sh",
      "rm -f /tmp/setup.sh"
    ]
  }
}
