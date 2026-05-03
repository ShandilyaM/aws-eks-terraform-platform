# Architecture

This document explains *why* the platform is shaped the way it is. The README
covers *what* it deploys; this is the long-form rationale.

## High-level view

```mermaid
flowchart LR
    subgraph User["Developer / Recruiter"]
      DEV[laptop]
    end

    subgraph CI["GitHub Actions"]
      PLAN[terraform-plan.yml]
      APPLY[terraform-apply.yml]
    end

    subgraph AWS["AWS"]
      direction TB
      VPC["VPC<br/>3 public + 3 private subnets"]
      EKS["EKS<br/>1.30 control plane"]
      NG["Managed node group<br/>2-6 t3.large"]
      ALB["Application Load Balancer<br/>(provisioned by AWS LBC)"]
      KMS[("KMS<br/>secrets encryption")]
      OIDC[OIDC provider]
    end

    subgraph K8S["Kubernetes"]
      LBC[aws-load-balancer-controller]
      CA[cluster-autoscaler]
      MS[metrics-server]
      APP[sample-app + HPA]
      KPS[kube-prometheus-stack]
    end

    DEV -->|git push| CI
    PLAN -->|OIDC| AWS
    APPLY -->|OIDC| AWS
    APPLY -->|terraform apply| EKS
    EKS --- OIDC
    EKS --- KMS
    OIDC -. trusts .-> LBC
    OIDC -. trusts .-> CA
    LBC -->|provisions| ALB
    NG --- EKS
    APP -. metrics .-> MS
    APP -. ServiceMonitor .-> KPS
    DEV -->|HTTPS| ALB --> APP
```

## Design decisions

### Managed node groups, not Karpenter (yet)

For a portfolio reference cluster, AWS managed node groups are the right
default:

- They're simple — one resource, one IAM role, one launch template.
- Lifecycle (drain, replace, version bumps) is handled by AWS.
- Cluster-autoscaler is a perfectly fine fit for a single, homogeneous node
  pool. The bin-packing benefits of Karpenter only show up once you have
  multiple workload shapes.

When this cluster grows past two or three workload classes (e.g. mixing GPU,
ARM, and spot workloads), the natural next step is to add Karpenter as a
*supplement* to the managed group, not a replacement.

### IRSA over node-instance IAM

The cluster's nodes carry the minimum IAM needed to *be a node*: register
with the cluster, pull from ECR, run SSM. They have **no** application
permissions.

Application-level IAM (calling AWS APIs from the AWS Load Balancer Controller,
cluster-autoscaler, ExternalDNS, future workloads) is granted via IRSA. That
gives us:

- A least-privilege IAM role per service account, scoped by namespace
- Trust policy bound to a specific
  `system:serviceaccount:<namespace>:<service-account>`, so a different pod in
  the same namespace cannot impersonate it
- A clean audit trail in CloudTrail — `AssumedRole` events tell you exactly
  which service account made each AWS API call

Node-instance IAM is the older, easier pattern and still fine for tiny
clusters, but it makes the blast radius of any pod escape equal to the union
of every workload's permissions. IRSA is the right default for anything
production-shaped.

### Single NAT vs. one-per-AZ

The `vpc` module defaults to `single_nat_gateway = true`. NAT gateways cost
~$32/month per gateway plus data transfer; three of them is ~$100/month
before any actual traffic.

For a portfolio environment that's a clear win. For real production, set
`single_nat_gateway = false` — losing the AZ that holds your single NAT means
every other AZ loses internet egress and your nodes' image pulls / S3
uploads start failing.

The module supports either; only the variable changes.

### kube-prometheus-stack vs. Amazon Managed Prometheus + Managed Grafana

AMP/AMG are great for shipping, but they:

- Push the integration boundary to AWS resources rather than Kubernetes ones
- Hide the Prometheus operator and ServiceMonitor patterns this project is
  meant to demonstrate
- Cost more for low traffic
- Make the demo less reproducible outside AWS

For a reference platform that's meant to be *read*, kube-prometheus-stack
in-cluster is the better artifact. The migration to AMP later is a couple of
remote_write lines in the values file.

### ALB ingress (AWS LBC) vs. NLB / API Gateway

ALBs are the right L7 ingress for the 95% case: HTTP routing, host/path
rules, ACM certificates, WAF integration. The AWS Load Balancer Controller's
target-type `ip` mode talks directly to pod IPs (via the VPC CNI), bypassing
kube-proxy and giving cleaner load distribution than the legacy NodePort
path.

NLB makes sense when you need preserved client IP at L4 or non-HTTP
protocols. API Gateway makes sense when you specifically want its
authorizer / throttle features. Neither is a better default than ALB.

### Single Helm-driven addons module vs. one module per addon

It would be clean to give each addon its own root module and `terraform apply`
each separately. We don't, because:

- Cluster addons are a single deploy unit operationally — you don't ship the
  AWS LBC without metrics-server
- They share the cluster's OIDC provider as input, so colocating them avoids
  passing the same outputs into multiple roots
- A single `module.addons` is easy to `-target` if you ever need to re-apply
  just the platform layer

### `aws_eks_node_group` + custom launch template

Managed node groups can take a launch template as input. We use that to:

- Force `IMDSv2` (`http_tokens = required`) — closes the SSRF-to-credential
  pivot
- Set `gp3` encrypted root volumes (cheaper and faster than `gp2`)
- Apply the cluster-autoscaler discovery tags
  (`k8s.io/cluster-autoscaler/<cluster> = owned`,
  `k8s.io/cluster-autoscaler/enabled = true`) on the *instances*, which is
  where the autoscaler looks

The launch template uses `create_before_destroy = true` so node-group updates
swap to a new template version cleanly.

### Why `ignore_changes = [scaling_config[0].desired_size]`

Once cluster-autoscaler is alive, the desired count of the node group is its
job. If Terraform also tries to manage `desired_size`, every `terraform apply`
fights the autoscaler — the cluster oscillates and pods get evicted for no
reason. Ignoring the field on the Terraform side makes it the autoscaler's
sole concern.

### `kubernetes_config_map_v1_data` for `aws-auth`

EKS creates the `aws-auth` configmap itself when the first managed node group
joins. Using `kubernetes_config_map` with `metadata.annotations` would fight
EKS for ownership. `kubernetes_config_map_v1_data` patches data fields
without claiming ownership, which is the documented pattern for editing an
EKS-managed configmap from Terraform.

### Remote state in S3 + DynamoDB locking

State stays in an S3 bucket with versioning + SSE; locks live in a
PAY_PER_REQUEST DynamoDB table. The `backend.tf.example` ships with the
exact `aws s3api` / `aws dynamodb` commands to bootstrap them.

The `backend.tf` itself is gitignored so different environments
(`dev`/`staging`/`prod`) can keep different backend configs side-by-side
locally without leaking into commits.

### CI/CD: OIDC, two roles, environment gate

- `terraform-plan.yml` runs on every PR, posts the plan as a PR comment, and
  uses a *plan-scoped* IAM role (read-only, plus `sts:AssumeRole` for state).
- `terraform-apply.yml` runs on `push: main` (or manual dispatch) under a
  GitHub `environment: production` gate, which requires a human reviewer
  before the apply step starts. Auth is GitHub OIDC; no static AWS keys live
  in the repo or in GitHub secrets.

The actual role ARNs are commented out — the workflow files parse and run
`fmt`/`validate`/`plan` (with `-backend=false`) without any AWS creds, but
won't actually apply until you wire up the role.

## Failure modes worth knowing about

| Symptom                                          | Cause                                                  | Fix                                                                 |
| ------------------------------------------------ | ------------------------------------------------------ | ------------------------------------------------------------------- |
| `terraform destroy` hangs on a security group    | AWS LBC left an orphan ALB / target group              | Delete the ALB + TGs in the EC2 console, then re-run destroy        |
| Ingress sits in "pending" forever                | Subnet tags missing                                    | Confirm `kubernetes.io/role/elb` and `.../cluster/<name>` tags      |
| `aws-auth` looks empty                           | Race between node group create and the configmap patch | The `depends_on = [aws_eks_node_group.this]` in `eks/main.tf` fixes |
| cluster-autoscaler does nothing                  | ASG missing the `enabled` discovery tag                | The launch template's `tag_specifications` includes it              |
| Grafana login uses the chart-default credentials | `grafana-admin` secret didn't exist at install time    | `install-observability.sh` creates it; re-run after deleting        |
