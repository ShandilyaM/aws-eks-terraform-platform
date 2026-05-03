# irsa module

Reusable module that turns a `(namespace, service account, policy ARNs)` tuple
into an IAM role trusted by a specific EKS cluster's OIDC provider.

## What it creates

- An `aws_iam_role` whose `assume_role_policy` is a federated trust policy
  scoped to exactly one `system:serviceaccount:<namespace>:<service-account>`
- One `aws_iam_role_policy_attachment` per ARN in `policy_arns`

## Inputs

| Name                | Type           | Default | Description                                          |
| ------------------- | -------------- | ------- | ---------------------------------------------------- |
| `role_name`         | `string`       | n/a     | IAM role name.                                       |
| `oidc_provider_arn` | `string`       | n/a     | Cluster's OIDC provider ARN.                         |
| `oidc_provider_url` | `string`       | n/a     | Cluster's OIDC issuer (no scheme).                   |
| `namespace`         | `string`       | n/a     | Kubernetes namespace.                                |
| `service_account`   | `string`       | n/a     | Kubernetes service account name.                     |
| `policy_arns`       | `list(string)` | `[]`    | IAM policies to attach.                              |
| `tags`              | `map(string)`  | `{}`    | Tags.                                                |

## Outputs

| Name        | Description                  |
| ----------- | ---------------------------- |
| `role_arn`  | ARN of the IAM role.         |
| `role_name` | Name of the IAM role.        |

## Usage

```hcl
module "irsa_aws_lbc" {
  source = "./modules/irsa"

  role_name         = "my-cluster-aws-lbc"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  namespace         = "kube-system"
  service_account   = "aws-load-balancer-controller"
  policy_arns       = [aws_iam_policy.aws_lbc.arn]
}
```

The corresponding service account in Kubernetes must carry the annotation
`eks.amazonaws.com/role-arn = <module.irsa_*.role_arn>`. The Helm charts
installed by the `addons` module set this automatically.
