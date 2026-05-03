# aws-eks-terraform-platform

> Production-style Amazon EKS platform built with Terraform — VPC, IAM/IRSA, managed node groups, AWS Load Balancer Controller, autoscaling, and a kube-prometheus-stack observability layer.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.5-7B42BC?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EKS-FF9900?logo=amazonaws&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-1.30-326CE5?logo=kubernetes&logoColor=white)
![Helm](https://img.shields.io/badge/Helm-3.x-0F1689?logo=helm&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green)

---

## Overview

This repository is a reference implementation of an opinionated, production-grade Amazon EKS
platform. It is the kind of baseline I reach for when bootstrapping a new AWS account: a
network, a cluster, identity wiring, an ingress path, autoscaling, and observability — all
in one `terraform apply`.

It is intentionally **not** a wrapper around `terraform-aws-modules/*`. The VPC and EKS
modules in this repo are written from primitives (`aws_vpc`, `aws_subnet`, `aws_eks_cluster`,
`aws_eks_node_group`, `aws_iam_openid_connect_provider`, etc.) so the implementation is
inspectable end-to-end. The trade-off is more code; the benefit is no surprises.

## Architecture

```mermaid
flowchart TB
    subgraph Internet
        U[Users / Clients]
    end

    subgraph AWS["AWS Account / Region"]
        direction TB
        R53[Route53 / External DNS]

        subgraph VPC["VPC 10.0.0.0/16 — 3 AZs"]
            direction TB
            IGW[Internet Gateway]

            subgraph Public["Public Subnets (3 AZs)"]
                ALB["Application Load Balancer<br/>(provisioned by AWS LBC)"]
                NAT[NAT Gateway]
            end

            subgraph Private["Private Subnets (3 AZs)"]
                direction TB
                NG["EKS Managed Node Group<br/>(t3.large, IMDSv2, launch template)"]

                subgraph EKS["EKS Control Plane (managed)"]
                    API[API Server]
                    OIDC[OIDC Provider]
                end

                subgraph Workloads["Workloads"]
                    APP[sample-app<br/>Deployment + HPA]
                    LBC[aws-load-balancer-controller]
                    CA[cluster-autoscaler]
                    MS[metrics-server]
                end

                subgraph Observability["Namespace: monitoring"]
                    PROM[Prometheus]
                    GRAF[Grafana]
                    AM[Alertmanager]
                end
            end
        end

        KMS[(KMS<br/>EKS secrets)]
        S3[(S3<br/>tfstate)]
        DDB[(DynamoDB<br/>state lock)]
    end

    U --> R53 --> ALB --> APP
    NG --> NAT --> IGW
    EKS -. encrypts .-> KMS
    LBC -. provisions .-> ALB
    CA -. scales .-> NG
    APP -. scrapes .-> PROM
    PROM --> GRAF
    PROM --> AM

    classDef aws fill:#FF9900,stroke:#232F3E,color:#232F3E;
    classDef k8s fill:#326CE5,stroke:#fff,color:#fff;
    class ALB,NAT,IGW,EKS,API,OIDC,KMS,S3,DDB,R53 aws;
    class APP,LBC,CA,MS,PROM,GRAF,AM,NG k8s;
```

## What this demonstrates

- **EKS lifecycle management** — cluster creation, version pinning (1.30), control-plane
  logging, KMS envelope encryption of Kubernetes secrets, OIDC provider wiring.
- **Terraform module design** — small, composable modules (`vpc`, `eks`, `irsa`, `addons`),
  each with explicit `variables.tf` / `outputs.tf` and a per-module `README.md`.
- **Networking from scratch** — multi-AZ VPC, public + private subnet tiers, route tables,
  NAT (single-NAT mode for cost), tags required by the AWS Load Balancer Controller and
  cluster-autoscaler.
- **IRSA (IAM Roles for Service Accounts)** — a reusable `irsa` module that turns a
  `(namespace, service account, policy ARNs)` tuple into a properly trusted IAM role.
  Used for the AWS Load Balancer Controller and cluster-autoscaler.
- **Helm-based platform addons** — AWS Load Balancer Controller, metrics-server,
  cluster-autoscaler, optional ExternalDNS, all driven by Terraform's `helm_release`.
- **Workload patterns** — sample nginx app with `Deployment`, `Service`, `Ingress`
  (ALB-class, internet-facing), `ConfigMap`, and `HorizontalPodAutoscaler`.
- **Observability** — kube-prometheus-stack with persistent volumes, retention policy,
  ServiceMonitor selection, and a Grafana admin password sourced from a Kubernetes secret.
- **CI/CD hygiene** — `terraform fmt`/`validate`/`tflint`/`plan` on PR, gated `apply` on
  push to `main` via a GitHub Actions environment with required reviewers. AWS auth is
  GitHub OIDC, no static credentials.
- **Operational guardrails** — IMDSv2 required on nodes, control-plane log types enabled,
  remote state in S3 with DynamoDB locking, consistent tagging strategy.

## Repository layout

```
aws-eks-terraform-platform/
├── README.md
├── LICENSE
├── Makefile
├── .gitignore
├── docs/
│   └── architecture.md
├── terraform/
│   ├── versions.tf
│   ├── providers.tf
│   ├── variables.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── backend.tf.example
│   ├── terraform.tfvars.example
│   └── modules/
│       ├── vpc/
│       │   ├── README.md
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   └── outputs.tf
│       ├── eks/
│       │   ├── README.md
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   └── outputs.tf
│       ├── irsa/
│       │   ├── README.md
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   └── outputs.tf
│       └── addons/
│           ├── README.md
│           ├── main.tf
│           ├── variables.tf
│           └── outputs.tf
├── k8s/
│   ├── namespace.yaml
│   └── sample-app/
│       ├── configmap.yaml
│       ├── deployment.yaml
│       ├── service.yaml
│       ├── ingress.yaml
│       └── hpa.yaml
├── observability/
│   ├── kube-prometheus-stack-values.yaml
│   └── install-observability.sh
└── .github/
    └── workflows/
        ├── terraform-plan.yml
        └── terraform-apply.yml
```

## Prerequisites

You'll need:

| Tool       | Version   | Notes                                      |
| ---------- | --------- | ------------------------------------------ |
| Terraform  | >= 1.5    | `tfenv` recommended                        |
| AWS CLI    | >= 2.13   | `aws sts get-caller-identity` should work  |
| kubectl    | >= 1.29   | client-side only                           |
| Helm       | >= 3.13   | for ad-hoc Helm installs                   |
| jq         | any       | used by helper scripts                     |
| make       | any       | wraps the common workflows                 |

And on the AWS side:

- An AWS account with quota for EKS, EC2 (3+ NAT-eligible EIPs aren't required since we
  use a single NAT), and an IAM principal that can create VPCs, EKS clusters, IAM roles,
  and KMS keys.
- An S3 bucket and DynamoDB table if you want remote state (see
  [`terraform/backend.tf.example`](./terraform/backend.tf.example)).

## Quickstart

```bash
# 1. Clone and enter the repo
git clone https://github.com/ShandilyaM/aws-eks-terraform-platform.git
cd aws-eks-terraform-platform

# 2. Configure your variables
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# edit terraform/terraform.tfvars to set region, cluster_name, etc.

# 3. (Optional) Configure remote state
cp terraform/backend.tf.example terraform/backend.tf
# edit terraform/backend.tf with your bucket and DynamoDB table

# 4. Init / plan / apply
make init
make plan
make apply        # ~15-20 minutes for a fresh cluster

# 5. Configure kubectl
make kubeconfig
kubectl get nodes

# 6. Install the platform addons (AWS LBC, metrics-server, autoscaler)
#    These are managed by Terraform, but you can also run them standalone:
make install-addons

# 7. Deploy the sample app and confirm the ALB
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/sample-app/
kubectl -n demo get ingress sample-app -w
# wait until ADDRESS shows an *.elb.amazonaws.com DNS name, then:
curl http://$(kubectl -n demo get ingress sample-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

# 8. Install observability
make install-observability
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
# Browse to http://localhost:3000 (admin / password from the secret)
```

## Cost note

Rough order-of-magnitude estimate for `us-east-1`, leaving the stack running 24/7:

| Resource                                      | Est. $/day |
| --------------------------------------------- | ---------: |
| EKS control plane ($0.10/hr)                  |       2.40 |
| 2x t3.large on-demand ($0.0832/hr each)       |       4.00 |
| 1x NAT gateway ($0.045/hr + $0.045/GB)        |       1.10 |
| 1x ALB ($0.0225/hr + LCU)                     |       0.60 |
| EBS gp3 volumes (Prometheus 50Gi + nodes)     |       0.40 |
| KMS, CloudWatch logs, S3, DynamoDB            |     ~ 0.20 |
| **Total**                                     |  **~$8.70/day** |

Tear it down when you're not using it. (`make destroy`.)

## Cleanup

```bash
# 1. Delete workloads first so the AWS LBC can deregister the ALB cleanly.
kubectl delete -f k8s/sample-app/ --ignore-not-found
helm -n monitoring uninstall kube-prometheus-stack || true

# 2. Then destroy the platform.
make destroy
```

If `terraform destroy` ever stalls on a security group ENI created by the AWS LBC, the
fix is almost always: delete the orphaned ALB and its target groups in the console, then
re-run `destroy`.

## Design decisions

See [`docs/architecture.md`](./docs/architecture.md) for the long-form rationale on:

- managed node groups vs. self-managed / Karpenter
- IRSA vs. node-instance IAM
- single NAT vs. one-per-AZ
- kube-prometheus-stack vs. Amazon Managed Prometheus
- ALB ingress vs. NLB / API Gateway

## License

MIT — see [`LICENSE`](./LICENSE). Copyright (c) 2026 Shandilya M.
