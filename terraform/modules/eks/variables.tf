variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes minor version for the EKS control plane."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID the cluster runs in."
  type        = string
}

variable "control_plane_subnet_ids" {
  description = "Subnets for the EKS control plane ENIs (typically private)."
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Subnets the managed node group launches into (typically private)."
  type        = list(string)
}

variable "node_instance_types" {
  description = "EC2 instance types for the managed node group."
  type        = list(string)
}

variable "capacity_type" {
  description = "ON_DEMAND or SPOT for the managed node group."
  type        = string
  default     = "ON_DEMAND"
}

variable "node_desired_size" {
  description = "Desired node count."
  type        = number
}

variable "node_min_size" {
  description = "Minimum node count."
  type        = number
}

variable "node_max_size" {
  description = "Maximum node count."
  type        = number
}

variable "node_volume_size" {
  description = "Root EBS volume size for nodes (GiB, gp3)."
  type        = number
  default     = 50
}

variable "public_access_cidrs" {
  description = "CIDRs allowed to reach the public API endpoint."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "environment" {
  description = "Logical environment label, propagated to node labels and tags."
  type        = string
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}
