# vpc module

Builds a multi-AZ VPC suitable for an EKS cluster. Hand-rolled (no
`terraform-aws-modules/vpc`), so the resource graph is fully visible.

## What it creates

- 1x VPC (DNS hostnames + DNS support enabled)
- 1x Internet Gateway
- N public subnets, one per AZ, with `map_public_ip_on_launch = true`
- N private subnets, one per AZ
- N or 1 NAT gateway(s) + EIPs (controlled by `single_nat_gateway`)
- 1 public route table + N private route tables
- VPC flow logs (REJECT traffic) → CloudWatch Logs, 14-day retention
- The Kubernetes-required subnet tags:
  - public: `kubernetes.io/role/elb = 1`
  - private: `kubernetes.io/role/internal-elb = 1`
  - both: `kubernetes.io/cluster/<cluster_name> = shared`

## Inputs

| Name                | Type           | Default | Description                                                  |
| ------------------- | -------------- | ------- | ------------------------------------------------------------ |
| `name`              | `string`       | n/a     | Prefix for all resource names.                               |
| `vpc_cidr`          | `string`       | n/a     | VPC CIDR. Assumed /16; subnets are /20 slices.               |
| `azs`               | `list(string)` | n/a     | AZs to deploy subnets into.                                  |
| `cluster_name`      | `string`       | n/a     | Used in the `kubernetes.io/cluster/<name>` subnet tag.       |
| `single_nat_gateway`| `bool`         | `true`  | One NAT total (cost) vs. one per AZ (HA).                    |
| `tags`              | `map(string)`  | `{}`    | Tags merged into every resource.                             |

## Outputs

| Name                  | Description                            |
| --------------------- | -------------------------------------- |
| `vpc_id`              | VPC ID.                                |
| `vpc_cidr`            | VPC CIDR.                              |
| `public_subnet_ids`   | Public subnet IDs.                     |
| `private_subnet_ids`  | Private subnet IDs.                    |
| `internet_gateway_id` | IGW ID.                                |
| `nat_gateway_ids`     | NAT gateway IDs (1 or N).              |

## Usage

```hcl
module "vpc" {
  source = "./modules/vpc"

  name               = "shandilya-platform"
  vpc_cidr           = "10.0.0.0/16"
  azs                = ["us-east-1a", "us-east-1b", "us-east-1c"]
  cluster_name       = "shandilya-platform"
  single_nat_gateway = true

  tags = {
    Environment = "dev"
  }
}
```
