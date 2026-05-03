output "aws_load_balancer_controller_release" {
  description = "Helm release name for the AWS Load Balancer Controller."
  value       = helm_release.aws_load_balancer_controller.name
}

output "metrics_server_release" {
  description = "Helm release name for metrics-server."
  value       = helm_release.metrics_server.name
}

output "cluster_autoscaler_release" {
  description = "Helm release name for cluster-autoscaler."
  value       = helm_release.cluster_autoscaler.name
}

output "external_dns_release" {
  description = "Helm release name for ExternalDNS (empty if disabled)."
  value       = var.enable_external_dns ? helm_release.external_dns[0].name : ""
}
