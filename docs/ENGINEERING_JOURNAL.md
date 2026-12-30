# Engineering journal — Project 2 `fleetops-aws`

Format — incidents: context, symptom, hypotheses, investigation, root cause, fix, lesson. Casses: experiment, result, lesson.
The admin IP is written `ADMIN_IP/32` on purpose.

---

# Part A — Incidents (unplanned)

### A1. CI: `Not authorized to perform sts:AssumeRoleWithWebIdentity`
- **Context:** first run of the `terraform-plan` workflow on a PR, authenticating to AWS through GitHub OIDC (role `fleetops-ci-plan`, created in `bootstrap/`).
- **Symptom:** `aws-actions/configure-aws-credentials` retried "Assuming role with OIDC" ~12 times, then failed.
- **Hypotheses:** OIDC provider missing · wrong role ARN in the GitHub variable · `aud` mismatch · `sub` mismatch in the trust policy.
- **Investigation:** `aws iam list-open-id-connect-providers` → present. `aws iam get-role … AssumeRolePolicyDocument` → trust policy as written (`sub = repo:imane-ait/fleetops-aws:pull_request`). Temporary workflow step requesting the OIDC token and printing only its claims (never the token) + the role variable in brackets to reveal stray spaces.
- **Root cause:** GitHub sent `sub = repo:imane-ait@<owner_id>/fleetops-aws@<repo_id>:pull_request` — the format with immutable IDs.
- **Fix:** trust policy `sub` set to the exact value sent, `apply` in `bootstrap/` (1 in-place change), rerun → green.
- **What I hadn't thought of:** a tutorial's claim format is not a contract. Also, my debug step first sat *after* the failing step and was skipped — GitHub runs steps in file order and skips everything after a failure.
- **Lesson:** debug OIDC by reading the real claims. The ID-based `sub` blocks "repo resurrection" (a deleted repo recreated with the same name by someone else).

### A2. `git push` rejected: token without `workflow` permission
- **Symptom:** `refusing to allow a Personal Access Token to create or update workflow … without workflow scope`.
- **Root cause:** GitHub requires an explicit permission to change `.github/workflows/` (workflows run code with access to repo secrets).
- **Fix:** fine-grained token limited to this repo (Contents + Workflows read/write, 30-day expiry); old token removed from the credential store, then revoked.
- **Side issue:** in the VS Code terminal, Git handed the password prompt to a dead VS Code helper (`ECONNREFUSED …/vscode-git-*.sock`) → no prompt, anonymous push refused. Fix: plain WSL terminal, or `unset GIT_ASKPASS VSCODE_GIT_*`.
- **Lesson:** fine-grained, repo-scoped, expiring tokens — least privilege applies to GitHub too.

### A3. Ansible `ping`: `ssh: connect to host … port 22: Connection timed out`
- **Context:** first Ansible run after rebuilding the infra, several days after the last session.
- **Symptom:** timeout (not "refused") on port 22.
- **Hypotheses:** instance still booting · SG blocking · wrong IP in the inventory.
- **Investigation:** current public IP (`curl https://checkip.amazonaws.com`) vs the source of the SSH rule (`describe-security-group-rules`) → different; instance status `ok/ok`.
- **Root cause:** the ISP changed my home IP; the SG silently drops packets from any other source → timeout.
- **Fix:** `admin_cidr` updated in `terraform.tfvars` → plan `1 to change` (in place, nothing else touched) → apply → `pong`. GitHub secret `ADMIN_CIDR` updated too.
- **Lesson:** a timeout means "something drops packets" (often an SG or a missing route); "connection refused" means the host answered but nothing listens. Restricting SSH to a home IP is fragile → Session Manager is the production answer.

### A4. Smaller gotchas worth remembering
- **WSL DNS timeout** (`lookup registry.terraform.io on 10.255.255.254:53: i/o timeout`) during `terraform init` → WSL's DNS relay, not Terraform. Transient; `wsl --shutdown` fixes it if it persists.
- **Module inputs rejected** (`An argument named "name_prefix" is not expected here`) → the module's `variables.tf` was missing/unsaved: Terraform found the module but no `variable` blocks.
- **`ansible-vault create` refuses an existing file** → `ansible-vault edit` for an existing vault; an empty file can simply be deleted and recreated.
- **`terraform destroy` "leftovers"** in the Resource Groups Tagging API → stale index; the EC2/RDS APIs are the source of truth.
- **Placeholders** (`sgr-XXXX`, `DB_ENDPOINT`) copied literally → read errors as "this value doesn't exist" before suspecting the system.

---

# Part B — Planned casses (broken on purpose)

### B1. Remote state bootstrap
- `bootstrap/` creates the S3 bucket (versioning, SSE-S3, public access block, TLS-only bucket policy, `prevent_destroy`) with **local** state; `infra/` stores its state in that bucket with `use_lockfile = true`.
- Verified with `get-bucket-versioning`, `get-bucket-encryption`, `get-public-access-block`, `get-bucket-policy`, and a plan → `No changes`.

### B2. Drift — a managed SG rule modified by hand
- **Experiment:** changed the SSH rule source in the console to `203.0.113.10/32`, then `terraform plan`.
- **Result:** `~ update in-place`, `cidr_ipv4 = "203.0.113.10/32" -> "ADMIN_IP/32"`, same rule ID, `1 to change`. Repaired with `plan -out` + `apply`, then `No changes`.
- **Lesson:** every plan refreshes each resource in the state and proposes to undo differences — but only when someone runs `plan`.

### B3. Drift — a new SG rule added by hand (blind spot)
- **Experiment:** added TCP 8080 from `0.0.0.0/0` via the CLI, confirmed it existed, then `terraform plan`.
- **Result:** `No changes` — while a port was open to the internet.
- **Root cause:** separate rule resources; Terraform only refreshes what is in its state (`terraform state list`). Inline `ingress {}` blocks would make Terraform own the whole list.
- **Fix:** removed by hand with `revoke-security-group-ingress`.
- **Trade-off:** separate rules avoid the app ↔ db dependency cycle and are the current provider recommendation; the cost is non-exclusive ownership.
- **Lesson:** cover with no console write access, AWS Config (`restricted-common-ports`), periodic audits.

### B4. State locking — two operations at once
- **Experiment:** terminal 1 `apply -replace=…` left at the confirmation prompt (lock held); terminal 2 `aws s3 ls` + `terraform plan`.
- **Result:** `terraform.tfstate.tflock` present in S3; terminal 2 → `Error acquiring the state lock` with Lock Info. After answering `no`, the lock object disappeared and plan worked.
- **Lesson:** `-lock-timeout=60s` waits instead of failing (used in CI); `force-unlock` only for a lock left by a crashed process.

### B5. Refactor into modules without recreating anything
- **Experiment:** moved resources into `modules/network` and `modules/security`, 15 `moved` blocks, `init`, `plan`.
- **Result:** 15 "has moved to" lines, `0 to add, 0 to change, 0 to destroy`; `apply` recorded the new addresses; next plan clean.
- **Lesson:** moving into a module changes the state address. Keep resource names and SG descriptions identical (a description change forces replacement).

### B6. Network proof — DB private, reachable only from the app host
- From the admin PC: endpoint resolves to `10.0.11.x`; TCP 5432 → timeout.
- From the EC2: `nc -zv <endpoint> 5432` → `succeeded`.
- On the EC2: IMDSv1 → `401`, IMDSv2 with token → OK; HTTPS egress OK.

### B7. Network casse — port mismatch between the two SG sides
- **Experiment:** changed `db_from_app` (SG db ingress) from 5432 to 5433 in code, applied.
- **Symptom:** `nc` from the EC2 → silent timeout; no error anywhere says "security group".
- **Diagnosis, bottom-up:** DNS (private IP ✅) → routing (`local` 10.0.0.0/16 ✅) → SG app egress (5432 → SG db ✅) → SG db ingress (**5433** ← SG app ❌).
- **Fix:** `git restore`, plan/apply, `nc` → `succeeded`.
- **Lesson:** an SG-to-SG flow needs **both** sides to match (egress of the source **and** ingress of the destination). The change was visible in the plan — that's what PR review + CI plan are for. Reachability Analyzer automates this diagnosis (paid per analysis).

### B8. Ansible idempotence
- **Experiment:** `ansible-playbook site.yml` twice (roles ssh_hardening, docker, k3s).
- **Result:** first run `changed>0` with handlers firing; second run `changed=0`, no handler.
- **What makes it work:** state-describing modules (`apt state=present`, `template`, `service state=started`); `creates:` on the k3s install command; `changed_when: false` on read-only commands (node readiness check); handlers that run only when notified.
- **Proof of effect:** `sshd -T` shows `passwordauthentication no`, `permitrootlogin no`, `maxauthtries 3`, `allowusers ubuntu`; password login → `Permission denied (publickey)`; key login OK; `docker run hello-world` OK; node `Ready`; `k3s secrets-encrypt status` → Enabled; `config.yaml` unreadable by `ubuntu`.

---

# Part C — Concepts

### C1. `bootstrap/` vs `infra/`
- State = Terraform's memory → remote, versioned, encrypted, locked. Chicken-and-egg: the bucket is created by a separate config with local state, never destroyed.
- `bootstrap/` also holds what must survive `infra` destroys: the GitHub OIDC provider and the CI role.

### C2. Source of truth for "is it deleted?"
- The Resource Groups Tagging API is an asynchronous index; ask the service API (`ec2 describe-…`, `rds describe-…`).

### C3. CI with GitHub OIDC
- GitHub issues a short-lived signed token per run; AWS trusts GitHub's issuer, checks `aud` and `sub`, returns 1-hour credentials for one role.
- Role: `ReadOnlyAccess` + put/delete on `infra/terraform.tfstate.tflock` only. No apply in CI. Workflow permissions: `id-token: write`, `contents: read`.

### C4. Modules — when and how
- Start flat; extract a module when a group is reused, the folder gets crowded, or teams own different parts.
- Three questions: created in AWS → resource (`main.tf`); a choice → input (`variables.tf`); needed outside → output (`outputs.tf`). Rules of the module stay hardcoded.

### C5. Ansible structure
- `site.yml` calls roles; a role = `tasks/` (steps), `templates/` (Jinja2 files with holes), `defaults/` (overridable values), `handlers/` (run only if notified). Folder names are conventions Ansible relies on.
- Secrets: `group_vars/all/vault.yml` (encrypted) + `vars.yml` pointer (`k3s_token: "{{ vault_k3s_token }}"`).

---

# Watch-outs (things I must pay attention to)
1. Home IP changes → SSH timeouts. Check it at the start of every session (and the `ADMIN_CIDR` secret).
2. The EC2 IP changes after every apply → regenerate `ansible/inventory.ini`; `StrictHostKeyChecking=accept-new` handles the new host key.
3. `ssh-agent` is per terminal → reload the key in each new terminal.
4. Never lose `~/.ansible/fleetops-vault-pass` (no recovery); never commit it.
5. Before committing the vault: `git show :ansible/group_vars/all/vault.yml | head -1` → `$ANSIBLE_VAULT`.
6. `terraform init` after adding/changing a module source; `-chdir=` to run Terraform from another folder.
7. Never change an SG `description` (forces replacement).
8. `--check` mode can fail when a task depends on an earlier one that check mode didn't really perform (Docker repo → package install).
9. `command`/`shell` tasks are always "changed" unless `creates:`/`changed_when:` says otherwise.
10. Verify deletions with the service APIs; RDS creation/deletion takes 5–10 minutes.