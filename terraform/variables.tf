variable "tenancy_ocid" {
  type        = string
  description = "OCID of the tenancy or organisation (found on website)"
  sensitive   = true
}

variable "user_ocid" {
  type        = string
  description = "OCID of the user account (found on website)"
  sensitive   = true
}

variable "private_key_path" {
  type        = string
  description = "Path to the API private key"
}

variable "fingerprint" {
  type        = string
  description = "The API key's fingerprint (found on website)"
  sensitive   = true
}

variable "region" {
  type        = string
  description = "Region of the user/account. Also the location of the server"
  default     = "uk-london-1"
}

variable "compartment_ocid" {
  type        = string
  description = "OCID of the compartment or group (can be set to the tenancy OCID)"
  sensitive   = true
}

variable "availability_domain_index" {
  type        = number
  description = "Index of the availability domain to use (usually 0 works fine)"
  default     = 0
}

variable "ssh_key_path" {
  type        = string
  description = "Path to the public key used to SSH into the server"
}

variable "user_password" {
  type        = string
  description = "Password for the VM user"
  sensitive   = true
}
