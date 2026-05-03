output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "cluster_oidc_provider_arn" {
  description = "ARN of the IAM OIDC provider used for IRSA."
  value       = module.eks.oidc_provider_arn
}

output "vpc_id" {
  description = "ID of the VPC the cluster runs in."
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnet IDs (where nodes and the control plane ENIs live)."
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs (where internet-facing ALBs land)."
  value       = module.vpc.public_subnet_ids
}

output "kubeconfig_command" {
  description = "Command to update your local kubeconfig for this cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "alb_dns_hint" {
  description = "Where to look for the ALB DNS once the sample app is deployed."
  value       = "kubectl -n demo get ingress sample-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}
