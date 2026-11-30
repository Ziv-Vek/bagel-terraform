variable "cluster_name" {
  description = "The EKS cluster the Pod Identity associations belong to. Also prefixes every role name."
  type        = string
}

variable "secret_readers" {
  description = "One read-only role per key, limited to the Secrets Manager names that start with the value, e.g. { dev = \"dev/\" }. Each SecretStore names one of these roles."
  type        = map(string)

  validation {
    condition     = alltrue([for prefix in values(var.secret_readers) : endswith(prefix, "/")])
    error_message = "Each secret_readers value must end with /, so dev/ can't also match dev-other/."
  }
}
