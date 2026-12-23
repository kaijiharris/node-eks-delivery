# Settings in one place. The defaults work as they are.

variable "aws_region" {
  description = "AWS region for every resource"
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Prefix for resource names; the cluster is <project_name>-eks. Also set in the Jenkinsfile, the CI workflow and the two add-on values files."
  type        = string
  default     = "demo"
}

variable "kubernetes_version" {
  description = "EKS version. 1.36 is in standard support until Aug 2027."
  type        = string
  default     = "1.36"
}

variable "vpc_cidr" {
  description = "IP range for the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "node_instance_type" {
  description = "Worker node size"
  type        = string
  default     = "t3.small"
}

variable "node_min" {
  description = "Nodes always on"
  type        = number
  default     = 1
}

variable "node_max" {
  description = "Most nodes the group may scale to"
  type        = number
  default     = 4
}
