variable "contabo_client_id" {
  type      = string
  sensitive = true
}

variable "contabo_client_secret" {
  type      = string
  sensitive = true
}

variable "instance_id" {
  type = string
}

variable "snapshot_name" {
  type    = string
  default = "b2-shopping-deployed"
}

variable "snapshot_description" {
  type    = string
  default = "Customer app deployment snapshot"
}
