# fleetops-aws

> **The problem:** FleetOps is already containerized, but the place it runs is hand-built: nobody can rebuild it reliably, prove who can reach the database, or review a change before it hits production.
>
> **The architecture, in 3 pillars:**
> 1. **Secure network foundation:** a VPC with public and private subnets, explicit routing, and least-privilege Security Groups.
> 2. **Runtime:** a hardened EC2 host configured by Ansible (Docker + k3s), with a PostgreSQL database (RDS) isolated in the private subnet.
> 3. **Controlled change:** encrypted remote state with locking, and a GitHub Actions pipeline that runs `terraform plan` on every Pull Request through OIDC (no stored cloud keys).
>
> **Key trade-offs and risks:** no NAT Gateway (≈ $33/month saved), so the database has no internet egress and the app host sits in a public subnet behind strict Security Groups; the environment is destroyed after each session to keep cost under $5/month; a single Availability Zone means no high availability (lab scope, not production).
>
> **How success is measured:** the whole environment is rebuilt from an empty account with one command and removed with one command; a plan right after apply shows 0 changes; the database is provably unreachable from the internet; every change is reviewed as a plan in a PR before it is applied.
