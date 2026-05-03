variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "region" {
  description = "AWS region the cluster is in."
  type        = string
}

variable "aws_lbc_role_arn" {
  description = "IRSA role ARN for the AWS Load Balancer Controller."
  type        = string
}

variable "cluster_autoscaler_role_arn" {
  description = "IRSA role ARN for cluster-autoscaler."
  type        = string
}

variable "enable_external_dns" {
  description = "Whether to install ExternalDNS."
  type        = bool
  default     = false
}

variable "external_dns_role_arn" {
  description = "IRSA role ARN for ExternalDNS. Required if enable_external_dns = true."
  type        = string
  default     = ""
}

variable "external_dns_hosted_zone_id" {
  description = "Route53 hosted zone ID — used to derive the domainFilter."
  type        = string
  default     = ""
}

variable "external_dns_domain_filter" {
  description = "Domain to restrict ExternalDNS to (e.g. example.com)."
  type        = string
  default     = ""
}

variable "aws_lbc_chart_version" {
  description = "Chart version for aws-load-balancer-controller."
  type        = string
  default     = "1.8.1"
}

variable "metrics_server_chart_version" {
  description = "Chart version for metrics-server."
  type        = string
  default     = "3.12.1"
}

variable "cluster_autoscaler_chart_version" {
  description = "Chart version for cluster-autoscaler."
  type        = string
  default     = "9.37.0"
}

variable "external_dns_chart_version" {
  description = "Chart version for external-dns."
  type        = string
  default     = "1.14.5"
}

variable "tags" {
  description = "Tags (currently unused by Helm but kept for parity)."
  type        = map(string)
  default     = {}
}
