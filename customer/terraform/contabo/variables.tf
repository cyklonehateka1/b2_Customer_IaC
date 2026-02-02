variable "vps_host" {
  type = string
}

variable "ssh_user" {
  type    = string
  default = "root"
}

variable "ssh_private_key_path" {
  type = string
}

variable "ssh_port" {
  type    = number
  default = 22
}

variable "environment" {
  type    = string
  default = "production"
}

variable "app_name" {
  type        = string
  default     = "b2-shopping"
  description = "App name for paths (e.g. /opt/b2-shopping). B2 Shopping."
}

variable "timezone" {
  type    = string
  default = "UTC"
}

variable "enable_node_exporter" {
  type    = bool
  default = true
}

variable "disable_password_auth" {
  type    = bool
  default = true
}
