variable "name" {
  description = "Name prefix used for all resources in the module."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC. Module assumes /16 and slices /20s."
  type        = string
}

variable "azs" {
  description = "Availability zones to spread subnets across."
  type        = list(string)
}

variable "cluster_name" {
  description = "EKS cluster name. Used in the kubernetes.io/cluster/<name> subnet tags."
  type        = string
}

variable "single_nat_gateway" {
  description = "If true, provision a single NAT gateway. Otherwise one per AZ."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}
