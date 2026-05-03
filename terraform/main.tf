###############################################################################
# Root module — wires together vpc, eks, irsa (per-addon), and addons.
###############################################################################

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

locals {
  azs = length(var.azs) > 0 ? var.azs : slice(data.aws_availability_zones.available.names, 0, 3)

  common_tags = merge(
    {
      Project     = var.cluster_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Owner       = "platform-team"
      Repository  = "github.com/ShandilyaM/aws-eks-terraform-platform"
    },
    var.tags,
  )
}

###############################################################################
# Networking
###############################################################################

module "vpc" {
  source = "./modules/vpc"

  name               = var.cluster_name
  vpc_cidr           = var.vpc_cidr
  azs                = local.azs
  cluster_name       = var.cluster_name
  single_nat_gateway = true
  tags               = local.common_tags
}

###############################################################################
# EKS control plane + managed node group
###############################################################################

module "eks" {
  source = "./modules/eks"

  cluster_name        = var.cluster_name
  kubernetes_version  = var.kubernetes_version
  vpc_id              = module.vpc.vpc_id
  control_plane_subnet_ids = module.vpc.private_subnet_ids
  node_subnet_ids     = module.vpc.private_subnet_ids
  node_instance_types = var.node_instance_types
  node_desired_size   = var.node_group_desired_size
  node_min_size       = var.node_group_min_size
  node_max_size       = var.node_group_max_size
  environment         = var.environment

  tags = local.common_tags
}

###############################################################################
# IRSA roles for cluster addons
###############################################################################

# AWS Load Balancer Controller — needs broad EC2/ELB permissions to provision
# ALBs and NLBs from Service / Ingress objects.
module "irsa_aws_lbc" {
  source = "./modules/irsa"

  role_name        = "${var.cluster_name}-aws-lbc"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  namespace        = "kube-system"
  service_account  = "aws-load-balancer-controller"
  policy_arns      = [aws_iam_policy.aws_lbc.arn]
  tags             = local.common_tags
}

# cluster-autoscaler — needs to describe ASGs and modify their desired capacity.
module "irsa_cluster_autoscaler" {
  source = "./modules/irsa"

  role_name         = "${var.cluster_name}-cluster-autoscaler"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  namespace         = "kube-system"
  service_account   = "cluster-autoscaler"
  policy_arns       = [aws_iam_policy.cluster_autoscaler.arn]
  tags              = local.common_tags
}

# ExternalDNS — optional. Can manage Route53 records on Ingress/Service objects.
module "irsa_external_dns" {
  count  = var.enable_external_dns ? 1 : 0
  source = "./modules/irsa"

  role_name         = "${var.cluster_name}-external-dns"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  namespace         = "kube-system"
  service_account   = "external-dns"
  policy_arns       = [aws_iam_policy.external_dns[0].arn]
  tags              = local.common_tags
}

###############################################################################
# IAM policies for the IRSA roles above
###############################################################################

# Source: https://github.com/kubernetes-sigs/aws-load-balancer-controller — pinned
# to a known-good policy for v2.7+. Trimmed for readability; exact policy JSON
# checked in alongside the controller's release notes.
resource "aws_iam_policy" "aws_lbc" {
  name        = "${var.cluster_name}-aws-lbc"
  description = "Permissions for the AWS Load Balancer Controller running in ${var.cluster_name}."
  policy      = file("${path.module}/policies/aws-lbc-policy.json")
  tags        = local.common_tags
}

resource "aws_iam_policy" "cluster_autoscaler" {
  name        = "${var.cluster_name}-cluster-autoscaler"
  description = "Permissions for cluster-autoscaler running in ${var.cluster_name}."
  policy      = data.aws_iam_policy_document.cluster_autoscaler.json
  tags        = local.common_tags
}

data "aws_iam_policy_document" "cluster_autoscaler" {
  statement {
    sid    = "ClusterAutoscalerAll"
    effect = "Allow"
    actions = [
      "autoscaling:DescribeAutoScalingGroups",
      "autoscaling:DescribeAutoScalingInstances",
      "autoscaling:DescribeLaunchConfigurations",
      "autoscaling:DescribeScalingActivities",
      "autoscaling:DescribeTags",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeLaunchTemplateVersions",
      "ec2:DescribeImages",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ClusterAutoscalerOwn"
    effect = "Allow"
    actions = [
      "autoscaling:SetDesiredCapacity",
      "autoscaling:TerminateInstanceInAutoScalingGroup",
      "autoscaling:UpdateAutoScalingGroup",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/${var.cluster_name}"
      values   = ["owned"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/enabled"
      values   = ["true"]
    }
  }
}

resource "aws_iam_policy" "external_dns" {
  count       = var.enable_external_dns ? 1 : 0
  name        = "${var.cluster_name}-external-dns"
  description = "Permissions for ExternalDNS to manage Route53 records."
  policy      = data.aws_iam_policy_document.external_dns[0].json
  tags        = local.common_tags
}

data "aws_iam_policy_document" "external_dns" {
  count = var.enable_external_dns ? 1 : 0

  statement {
    effect    = "Allow"
    actions   = ["route53:ChangeResourceRecordSets"]
    resources = ["arn:aws:route53:::hostedzone/${var.external_dns_hosted_zone_id}"]
  }
  statement {
    effect = "Allow"
    actions = [
      "route53:ListHostedZones",
      "route53:ListResourceRecordSets",
      "route53:ListTagsForResource",
    ]
    resources = ["*"]
  }
}

###############################################################################
# Cluster addons (AWS LBC, metrics-server, cluster-autoscaler, ExternalDNS)
###############################################################################

module "addons" {
  source = "./modules/addons"

  cluster_name = module.eks.cluster_name
  region       = var.region

  aws_lbc_role_arn             = module.irsa_aws_lbc.role_arn
  cluster_autoscaler_role_arn  = module.irsa_cluster_autoscaler.role_arn

  enable_external_dns        = var.enable_external_dns
  external_dns_role_arn      = var.enable_external_dns ? module.irsa_external_dns[0].role_arn : ""
  external_dns_hosted_zone_id = var.external_dns_hosted_zone_id

  tags = local.common_tags

  depends_on = [module.eks]
}
