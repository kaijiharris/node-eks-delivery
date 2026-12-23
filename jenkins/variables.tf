# Settings for the Jenkins server. The defaults match ../terraform; admin_cidr has no default on purpose.

variable "aws_region" {
  description = "Must match the cluster stack"
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Must match the cluster stack: the VPC, subnet, ECR repository and cluster are found by this prefix"
  type        = string
  default     = "demo"
}

variable "app_namespace" {
  description = "The only Kubernetes namespace Jenkins may change"
  type        = string
  default     = "hello-world"
}

variable "instance_type" {
  description = "2 vCPU / 4 GiB: room for Jenkins plus a docker build at the same time"
  type        = string
  default     = "t3.medium"
}

variable "root_volume_gb" {
  description = "Docker images and Jenkins workspaces live here"
  type        = number
  default     = 30
}

variable "jenkins_port" {
  description = "Port Jenkins listens on. Read at first boot only, so decide before the first apply."
  type        = number
  default     = 8080
}

variable "admin_cidr" {
  description = "My public IP as a /32: the one address that may open the Jenkins page. Passed at apply time (TF_VAR_admin_cidr), never committed."
  type        = string
  sensitive   = true # keeps my home IP out of the plan and apply output

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && endswith(var.admin_cidr, "/32")
    error_message = "The admin_cidr value must be one IPv4 address followed by /32, like 203.0.113.10/32."
  }
}

variable "github_hook_cidrs" {
  description = "GitHub's webhook source ranges (IPv4), from the hooks list at https://api.github.com/meta. The runbook passes the live list at apply time; the default is the list on Dec 12, 2026."
  type        = list(string)
  default = [
    "9.234.106.48/28",
    "9.234.98.160/28",
    "9.234.98.176/28",
    "192.30.252.0/22",
    "185.199.108.0/22",
    "140.82.112.0/20",
    "143.55.64.0/20",
  ]

  validation {
    condition     = alltrue([for c in var.github_hook_cidrs : can(cidrhost(c, 0)) && !strcontains(c, ":")])
    error_message = "Each GitHub hook range must be an IPv4 CIDR block (the server has no IPv6 address)."
  }
}

# Pinned tool versions, installed at first boot and checked against their published SHA-256.
variable "kubectl_version" {
  description = "Matches the cluster's minor version (1.36)"
  type        = string
  default     = "v1.36.5"
}

variable "kubectl_sha256" {
  type    = string
  default = "33bc88a24c3b09cf55bfd59e6ca977881b61fc3f25ab65bc80c65b430248648e"
}

variable "helm_version" {
  type    = string
  default = "v4.3.0"
}

variable "helm_sha256" {
  type    = string
  default = "86584a54def73570558f66f5111cc53dfed56689637ae32c1201205d494f54fb"
}
