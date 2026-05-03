# addons module

Installs cluster-wide platform addons via Helm.

## What it installs

| Release                            | Chart                                                      | Namespace     |
| ---------------------------------- | ---------------------------------------------------------- | ------------- |
| `aws-load-balancer-controller`     | `eks/aws-load-balancer-controller`                         | `kube-system` |
| `metrics-server`                   | `metrics-server/metrics-server`                            | `kube-system` |
| `cluster-autoscaler`               | `autoscaler/cluster-autoscaler`                            | `kube-system` |
| `external-dns` (optional)          | `external-dns/external-dns`                                | `kube-system` |

Each Helm release that needs AWS API access has its service account annotated
with the IRSA role ARN passed in by the caller.

## Inputs

| Name                                | Type     | Default     | Description                                                  |
| ----------------------------------- | -------- | ----------- | ------------------------------------------------------------ |
| `cluster_name`                      | `string` | n/a         | EKS cluster name.                                            |
| `region`                            | `string` | n/a         | AWS region.                                                  |
| `aws_lbc_role_arn`                  | `string` | n/a         | IRSA role ARN for the AWS LBC.                               |
| `cluster_autoscaler_role_arn`       | `string` | n/a         | IRSA role ARN for cluster-autoscaler.                        |
| `enable_external_dns`               | `bool`   | `false`     | Toggle ExternalDNS.                                          |
| `external_dns_role_arn`             | `string` | `""`        | IRSA role ARN for ExternalDNS.                               |
| `external_dns_domain_filter`        | `string` | `""`        | Domain ExternalDNS should manage (e.g. `dev.example.com`).   |
| `aws_lbc_chart_version`             | `string` | `1.8.1`     | aws-load-balancer-controller chart version.                  |
| `metrics_server_chart_version`      | `string` | `3.12.1`    | metrics-server chart version.                                |
| `cluster_autoscaler_chart_version`  | `string` | `9.37.0`    | cluster-autoscaler chart version.                            |
| `external_dns_chart_version`        | `string` | `1.14.5`    | external-dns chart version.                                  |

## Outputs

| Name                                   | Description                                |
| -------------------------------------- | ------------------------------------------ |
| `aws_load_balancer_controller_release` | Helm release name.                         |
| `metrics_server_release`               | Helm release name.                         |
| `cluster_autoscaler_release`           | Helm release name.                         |
| `external_dns_release`                 | Helm release name or `""` if disabled.     |
