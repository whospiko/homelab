variable "ssh_keys" {
  description = "List of SSH public keys to authorize on the containers"
  type        = list(string)
}
