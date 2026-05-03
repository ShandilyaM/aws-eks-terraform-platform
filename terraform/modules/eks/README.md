# eks module

Creates an EKS control plane, an OIDC provider for IRSA, a managed node group
backed by a custom launch template, and the `aws-auth` configmap mapping.

## What it creates

- KMS key + alias used for envelope encryption of Kubernetes `Secret` resources
- IAM role for the cluster, with `AmazonEKSClusterPolicy` and
  `AmazonEKSVPCResourceController` attached
- CloudWatch log group `/aws/eks/<cluster>/cluster` with 30-day retention
- `aws_eks_cluster` with all five control-plane log types enabled, secrets
  encryption, and both private + public endpoints (public CIDR allow-list
  configurable)
- `aws_iam_openid_connect_provider` wired to the cluster's OIDC issuer
- IAM role for nodes with the four standard managed policies
  (`AmazonEKSWorkerNodePolicy`, `AmazonEKS_CNI_Policy`,
  `AmazonEC2ContainerRegistryReadOnly`, `AmazonSSMManagedInstanceCore`)
- Launch template:
  - IMDSv2 required (`http_tokens = required`)
  - gp3 encrypted root volume
  - detailed monitoring enabled
  - cluster-autoscaler discovery tags on instances
- `aws_eks_node_group` referencing the launch template, with
  `ignore_changes = [scaling_config[0].desired_size]` so the autoscaler can
  manage capacity without drift
- A `kubernetes_config_map_v1_data` patch that adds the node role to `aws-auth`

## Inputs

| Name                         | Type           | Default       | Description                                     |
| ---------------------------- | -------------- | ------------- | ----------------------------------------------- |
| `cluster_name`               | `string`       | n/a           | Cluster name.                                   |
| `kubernetes_version`         | `string`       | n/a           | Control plane minor version (e.g. `1.30`).      |
| `vpc_id`                     | `string`       | n/a           | VPC ID.                                         |
| `control_plane_subnet_ids`   | `list(string)` | n/a           | Subnets for control plane ENIs.                 |
| `node_subnet_ids`            | `list(string)` | n/a           | Subnets the node group launches into.           |
| `node_instance_types`        | `list(string)` | n/a           | EC2 instance types.                             |
| `capacity_type`              | `string`       | `ON_DEMAND`   | `ON_DEMAND` or `SPOT`.                          |
| `node_desired_size`          | `number`       | n/a           | Desired node count.                             |
| `node_min_size`              | `number`       | n/a           | Min node count.                                 |
| `node_max_size`              | `number`       | n/a           | Max node count.                                 |
| `node_volume_size`           | `number`       | `50`          | Root volume GiB.                                |
| `public_access_cidrs`        | `list(string)` | `["0.0.0.0/0"]`| CIDRs allowed to hit the public API endpoint.   |
| `environment`                | `string`       | n/a           | Logical env label.                              |
| `tags`                       | `map(string)`  | `{}`          | Tags.                                           |

## Outputs

| Name                          | Description                                |
| ----------------------------- | ------------------------------------------ |
| `cluster_name`                | EKS cluster name.                          |
| `cluster_arn`                 | EKS cluster ARN.                           |
| `cluster_endpoint`            | API server endpoint.                       |
| `cluster_ca_certificate_b64`  | Base64 cluster CA cert.                    |
| `cluster_version`             | Kubernetes version.                        |
| `cluster_security_group_id`   | EKS-managed cluster SG ID.                 |
| `oidc_provider_arn`           | IAM OIDC provider ARN.                     |
| `oidc_provider_url`           | OIDC issuer URL (no scheme).               |
| `node_role_arn`               | Node IAM role ARN.                         |
| `node_group_name`             | Managed node group name.                   |
| `kms_key_arn`                 | KMS key ARN for secrets encryption.        |

## Notes

- We deliberately don't manage the EKS-default cluster security group; AWS
  creates it and we let nodes use it via the launch template's network
  configuration inferred from the node group.
- `ignore_changes` on `desired_size` is intentional — once cluster-autoscaler
  is running, the desired count is its job, not Terraform's.
