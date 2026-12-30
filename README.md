# fleetops-aws

> **The problem:** FleetOps is already containerized, but the place it runs is hand-built: nobody can rebuild it reliably, prove who can reach the database, or review a change before it hits production.
>
> **The architecture, in 3 pillars:**
> 1. **Secure network foundation** — a VPC with public and private subnets across 2 AZs, explicit routing, least-privilege Security Groups.
> 2. **Runtime** — a hardened EC2 host configured by Ansible (SSH hardening, Docker, k3s), with a PostgreSQL database (RDS) isolated in the private subnets.
> 3. **Controlled change** — encrypted remote state with locking, reusable Terraform modules, and a GitHub Actions pipeline that runs `terraform plan` on every Pull Request through OIDC (no stored cloud keys).
>
> **Key trade-offs and risks:** no NAT Gateway (≈ $33/month saved) — the database has no internet egress and the app host sits in a public subnet behind strict Security Groups; the environment is destroyed after each session to keep cost under $5/month; single EC2 and single-AZ RDS — no high availability (lab scope).
>
> **How success is measured:** the whole environment is rebuilt from an empty account with one command and removed with one command; a plan right after apply shows 0 changes; the database is provably unreachable from the internet; a second Ansible run reports `changed=0`; every change is reviewed as a plan in a PR before it is applied.

---

## Architecture

```mermaid
flowchart TB
    admin["Admin workstation<br/>(Terraform · Ansible)"]
    gh["GitHub Actions<br/>(plan on PR)"]

    subgraph aws["AWS — eu-west-3 (Paris)"]
        s3[("S3 state bucket<br/>versioned · encrypted · TLS-only<br/>native lock (use_lockfile)")]
        role["IAM role fleetops-ci-plan<br/>(OIDC, read-only)"]

        subgraph vpc["VPC 10.0.0.0/16"]
            igw["Internet Gateway"]
            subgraph pub["Public subnets 10.0.1.0/24 · 10.0.2.0/24 — RT: 0.0.0.0/0 → IGW"]
                ec2["EC2 t3.small · Ubuntu 24.04<br/>SSH hardened · Docker · k3s<br/>SG app"]
            end
            subgraph priv["Private subnets 10.0.11.0/24 · 10.0.12.0/24 — RT: local only"]
                rds[("RDS PostgreSQL 16<br/>not publicly accessible<br/>SG db")]
            end
        end
    end

    admin -- "SSH 22 (admin /32 only)" --> ec2
    admin -- "state read/write (HTTPS)" --> s3
    gh -- "OIDC → temporary credentials" --> role
    role -. "plan: read-only + lock" .-> s3
    ec2 -- "TCP 5432 (SG app → SG db)" --> rds
    ec2 -- "egress 80/443 (packages)" --> igw
```

Editable diagram: [`docs/fleetops-aws-architecture.drawio`](docs/fleetops-aws-architecture.drawio)

---

## Repository layout

```
bootstrap/   One-time, never destroyed: S3 state bucket, GitHub OIDC provider, CI role. Local state.
modules/     Reusable Terraform modules (no provider/backend — inherited from the caller)
  network/     VPC, IGW, subnets (for_each), route tables
  security/    Locked default SG, SG app, SG db, rules
  compute/     EC2 + key pair (IMDSv2, encrypted disk, lifecycle ignore_changes [ami])
  database/    RDS PostgreSQL + DB subnet group (AWS-managed password)
infra/       Root module: calls the modules, S3 backend, moved blocks. Applied/destroyed each session.
ansible/     Host configuration: roles ssh_hardening, docker, k3s; secrets in Ansible Vault
.github/     terraform-plan workflow (OIDC)
docs/        Architecture diagram
```

---

## Design decisions

### Network

| Decision | Why |
|---|---|
| `10.0.0.0/16`, 2 AZs | Room to grow; RDS requires a subnet group spanning ≥ 2 AZs |
| Public = route to the IGW; private = `local` route only | "Private" is enforced by routing, not by naming: there is no path from the internet to the private subnets |
| **No NAT Gateway** | ≈ $33/month from the moment it exists. The DB never needs the internet; the EC2 sits in a public subnet |
| `map_public_ip_on_launch = false` | No instance gets a public IP by accident; the EC2 receives one explicitly |
| Explicit route table associations | Nothing silently falls back to the VPC's main route table |

### Security

| Decision | Why |
|---|---|
| SSH only from one admin IP `/32` (validated input) | `0.0.0.0/0` or any range is rejected at `plan` |
| SG-to-SG rules (app → db on 5432) | Works whatever the instances' IPs; a stranger in the same subnet still can't reach the DB |
| DB SG has no egress rule | The DB never initiates connections (SGs are stateful: replies still flow) |
| Default SG locked (no rules) | Anything launched without an explicit SG is isolated, not open |
| Defense in depth for the DB | Two independent locks: no route from the internet **and** no open door |
| IMDSv2 required, encrypted EBS and RDS storage | Blocks SSRF-based credential theft; data encrypted at rest |
| RDS password generated and stored by AWS (Secrets Manager) | Never in code, tfvars, terminal history or Terraform state |
| SSH hardening (keys only, no root, `AllowUsers`, `MaxAuthTries 3`) | Removes brute-force and default-account attack paths |
| No `docker` group for `ubuntu` | Docker group membership is root-equivalent; `sudo docker` is used instead |
| k3s: kubeconfig `0600`, secrets encryption at rest | Kubernetes Secrets are encrypted, not just base64 |

### State and change management

| Decision | Why |
|---|---|
| Remote state in S3, versioned, encrypted, private, TLS-only | Survives a lost laptop, reachable from CI, recoverable |
| `use_lockfile = true` (no DynamoDB) | Native S3 locking (Terraform ≥ 1.10); `dynamodb_table` is deprecated |
| `bootstrap/` separate from `infra/` | Solves the chicken-and-egg of the state bucket; `destroy` in `infra/` never deletes Terraform's memory or the CI role |
| Modules + `moved` blocks | Refactored from a flat layout with a zero-change plan (no resource recreated) |
| CI via GitHub OIDC | No long-lived AWS key in GitHub; the role is assumable only by this repository's PRs |
| CI role = read-only + write on the lock object only | A modified workflow still can't change infrastructure |

---

## Run it

**Prerequisites:** Terraform ≥ 1.10, AWS CLI, Ansible (`pipx install --include-deps ansible`), an ed25519 SSH key, AWS credentials with admin rights.

```bash
# 1. One-time: state bucket + CI role (local state, never destroyed)
cd bootstrap && terraform init && terraform apply

# 2. Infrastructure — copy infra/example.tfvars to infra/terraform.tfvars and fill in your values
cd ../infra && terraform init && terraform plan -out=tfplan && terraform apply tfplan

# 3. Configuration
cd ../ansible
printf "[app]\nfleetops-app ansible_host=%s\n" "$(terraform -chdir=../infra output -raw ec2_public_ip)" > inventory.ini
eval "$(ssh-agent -s)" && ssh-add ~/.ssh/fleetops_ed25519
ansible-playbook site.yml          # second run must report changed=0

# 4. Tear down (state bucket and CI role stay)
cd ../infra && terraform destroy
```

The Ansible Vault password lives outside the repository (`~/.ansible/fleetops-vault-pass`, referenced in `ansible.cfg`).

---

## Verified behaviour (deliberate failures)

| Test | Result |
|---|---|
| Security Group rule changed by hand in the console | Detected by `terraform plan` (update in place) and reverted |
| Rule **added** by hand | **Not** detected — Terraform only refreshes what is in its state (separate rule resources). Mitigation: no console write access, AWS Config |
| Two concurrent operations | Second one refused: `Error acquiring the state lock` (`.tflock` object in S3) |
| Refactor into modules | 15 `moved` blocks → `0 to add, 0 to change, 0 to destroy` |
| DB from the internet / from the EC2 | Timeout (private IP, no route) / `succeeded` (SG-to-SG) |
| Port typo on the DB SG (5433) | Silent timeout; diagnosed layer by layer: DNS → routing → SG egress → SG ingress |
| Ansible run twice | `changed=0` on the second run |

---

## Cost

| Resource | Cost |
|---|---|
| S3 bucket, OIDC provider, IAM role (persistent) | ≈ cents/month |
| EC2 t3.small + public IPv4 + RDS db.t4g.micro (per session) | ≈ $0.05/hour |
| AWS Budget alert at $5/month (credits excluded) | Alerts on real usage, not the post-credit bill |

---

## Limitations and next steps

- **SSH tied to a home IP** — fragile when the ISP changes it. Next: AWS Systems Manager Session Manager (no port 22 open at all).
- **`ReadOnlyAccess` for CI** — broad; a tailored policy would be tighter.
- **No high availability** — single EC2, single-AZ RDS (`deletion_protection = false`, `skip_final_snapshot = true` because the lab is destroyed every session; the opposite in production).
- **Drift on unmanaged rules** — add AWS Config rules (`restricted-common-ports`) and a scheduled `terraform plan`.
- **Deploy FleetOps on k3s** — container image from Project 1, DB connection to RDS via a Kubernetes Secret.

Full write-ups (symptom, hypotheses, root cause, lesson): [`docs/ENGINEERING_JOURNAL.md`](docs/ENGINEERING_JOURNAL.md)