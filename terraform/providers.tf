###############################################################################
# Provider configuration.
#
# AWS is the primary provider. The Kubernetes and Helm providers are wired
# directly to the EKS cluster created by the eks module, using the cluster's
# CA cert and a token fetched on every plan/apply via the AWS CLI.
###############################################################################

provider "aws" {
  region = var.region

  default_tags {
    tags = local.common_tags
  }
}

# Token used by the kubernetes/helm providers below. Using `aws_eks_cluster_auth`
# means we don't need a kubeconfig file on disk for terraform to talk to the
# cluster.
data "aws_eks_cluster_auth" "this" {
  name = module.eks.cluster_name
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate_b64)
  token                  = data.aws_eks_cluster_auth.this.token
}

provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate_b64)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}
