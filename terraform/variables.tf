variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Logical environment (dev, staging, prod). Used in tags and names."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "cluster_name" {
  description = "EKS cluster name. Also used as a prefix for related resources."
  type        = string
  default     = "shandilya-platform"
}

variable "kubernetes_version" {
  description = "Kubernetes minor version for the EKS control plane."
  type        = string
  default     = "1.30"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability zones to use. If empty, the first three AZs of the region are used."
  type        = list(string)
  default     = []
}

variable "node_instance_types" {
  description = "EC2 instance types for the managed node group."
  type        = list(string)
  default     = ["t3.large"]
}

variable "node_group_desired_size" {
  description = "Desired node count for the managed node group."
  type        = number
  default     = 2
}

variable "node_group_min_size" {
  description = "Minimum node count (used by cluster-autoscaler)."
  type        = number
  default     = 2
}

variable "node_group_max_size" {
  description = "Maximum node count (used by cluster-autoscaler)."
  type        = number
  default     = 6
}

variable "enable_external_dns" {
  description = "Whether to install ExternalDNS as part of the addons module."
  type        = bool
  default     = false
}

variable "external_dns_hosted_zone_id" {
  description = "Route53 hosted zone ID ExternalDNS is allowed to manage. Required if enable_external_dns = true."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional tags merged into every taggable resource."
  type        = map(string)
  default     = {}
}
