# Project 29 — AWS Microservices CI/CD with GitOps

## Implementation Results

- Successfully deployed five microservices on Amazon EKS.
- Automated container builds and integration tests using GitHub Actions.
- Published SHA-tagged Docker images to Docker Hub.
- Implemented automatic GitOps reconciliation with Argo CD.
- Verified unattended deployment of application updates.
- Successfully rolled back from version 3 to version 2 using Git.
- Validated Redis-to-PostgreSQL vote processing.
- Used a single c7i-flex.large managed Kubernetes worker node.

This project is a demonstration environment, not a production HA deployment.

AWS adaptation of the actual NotHarshhaa DevOps Project 29 folder (three-tier voting application, originally Azure DevOps + ACR + AKS + Argo CD). The repository's overview table has a different description; this package follows the folder README.

**Source:** https://github.com/NotHarshhaa/DevOps-Projects/tree/master/DevOps-Project-29  
**Application:** https://github.com/dockersamples/example-voting-app

This starter uses GitHub Actions + Docker Hub + Amazon EKS + Argo CD. It preserves the original application's Python vote service, Node.js results service, .NET worker, Redis queue and PostgreSQL database. It does not include the upstream app bytes; the import script obtains them from the official Docker Samples repository and records the commit. No Azure accounts or long-lived AWS access keys in GitHub are required.

## Architecture

```mermaid
flowchart TD
  D[Developer] --> G[GitHub main branch]
  G --> CI[GitHub Actions: build and integration test]
  CI -->|3 SHA-tagged images| HUB[Docker Hub]
  CI -->|GitOps commit| K[Git: k8s/kustomization.yaml]
  K --> A[Argo CD on EKS]
  A -->|reconcile| E[EKS workload deployments]
  HUB -->|public images| E
  subgraph Voting namespace
    V[Python vote] --> R[Redis]
    R --> W[.NET worker]
    W --> P[PostgreSQL]
    P --> X[Node.js result]
  end
  E --> V
  E --> X
  E --> W
```

## What changed from Azure

| Azure original | AWS version |
|---|---|
| Azure VM/hosted agent | GitHub-hosted Ubuntu runner; local Linux/WSL or EC2 admin workstation |
| Azure DevOps Repos | GitHub repository |
| Azure Pipelines | .github/workflows/ci-gitops.yml |
| ACR | Three public Docker Hub repositories with source-SHA tags |
| AKS | EKS managed nodegroup provisioned by eksctl |
| ACR imagePullSecret | Not needed for public Docker Hub images |
| Azure PAT Bash script | GitHub's short-lived workflow token updates Kustomize |
| Argo CD NodePort | Private ClusterIP + kubectl port-forward |
| Kubernetes original YAML | AWS-compatible, single namespace, probes and resource requests |

## Estimated time

12.5–18 hours of active work; reserve 16–22 hours including learning and debugging. A workflow and infrastructure setup can be completed in less time if you already know IAM and EKS. Keep EKS off until CI passes. EKS control plane standard support alone costs $0.10 per hour, plus EC2, EBS, IPv4, data transfer and taxes. See https://aws.amazon.com/eks/pricing/ and AWS Pricing Calculator. Set a budget alert before provisioning; alerts are not spending caps.

## Before starting

- Bash (Ubuntu/WSL2, or Ubuntu EC2), Git, Docker Engine and Compose V2, curl, Python 3 (for static tests).
- AWS CLI v2, kubectl compatible with selected EKS version, up-to-date eksctl.
- AWS CLI credentials configured via IAM Identity Center or other authorized short-lived credentials. Use a lab account and a role authorized to create IAM, VPC, CloudFormation and EKS resources. Never use root credentials.
- GitHub account; create a new empty repository (main branch, unprotected for this lab's bot commit). Public is simplest for Argo CD; private supported with a read-only credential configured in Argo CD. Do not publish actual passwords/tokens. Branch protection will require a PR-based alternative to direct bot pushes.
- Region fixed to Mumbai (`ap-south-1`) in AWS infrastructure scripts; Docker Hub CI is region-independent.
- All commands below run from this extracted project root unless stated otherwise. The package does not provision an EC2 admin instance; use your existing host or WSL. If using EC2, restrict SSH to your IP and SSH-forward local browser ports instead of opening application ports.
- Verify tools: `git --version; docker --version; docker compose version; aws --version; kubectl version --client; eksctl version`.
- Verify AWS account: `aws sts get-caller-identity`. Do not paste credentials into chat or GitHub.

## Phase 1 — Import and test the actual app (1–1.5 hours)

```bash
bash scripts/import-upstream.sh
# Or pin a known upstream commit: bash scripts/import-upstream.sh <commit-sha>
cat upstream/UPSTREAM_COMMIT
docker compose up -d --build
docker compose ps
bash scripts/smoke-compose.sh
```

Open http://localhost:8080 (vote) and http://localhost:8081 (results). Both bind to loopback; if Compose runs on remote EC2, from your laptop use:

```bash
ssh -i YOUR_KEY.pem -L 8080:127.0.0.1:8080 -L 8081:127.0.0.1:8081 ubuntu@YOUR_EC2_IP
```

The test checks HTTP on both frontends, submits a fresh vote and checks that the SQL vote count grows. Review logs with `docker compose logs worker db result vote`. Stop with `docker compose down`; use `docker compose down -v` only if you want to remove the local demo database.

The original snapshot is under upstream/. Modify upstream/vote/app.py to change the two voting labels (observe the actual option variables). The build contexts are upstream/vote, upstream/result and upstream/worker. No modification to upstream app logic is necessary for the AWS adaptation.

## Phase 2 — Create Docker Hub repositories and CI credentials

Create three **public** repositories in your personal Docker Hub namespace:

- vottingapp-vote
- vottingapp-result
- vottingapp-worker

Public images are visible to anyone: never embed secrets or private material. Public repositories avoid Kubernetes image pull credentials; Docker Hub rate limits and fair-use policies still apply.

In Docker Hub account settings create a personal access token with repository Read & Write permissions, an appropriate expiration, and no Delete or Cloud Sandboxes access. Store the token only as a GitHub Actions repository secret:

- Repository variable `DOCKERHUB_USERNAME`: your Docker Hub username (not display name).
- Repository secret `DOCKERHUB_TOKEN`: the Docker Hub token.

Enable GitHub Actions. The workflow uses no AWS credentials. AWS CLI authorization and EKS infrastructure IAM roles remain necessary for creating/operating EKS. Do not create an AWS OIDC provider or ECR repositories for this variant.

## Phase 3 — Push project and run CI (2–3 hours)

If the extracted folder is not already a Git repository:

```bash
git init -b main
git add .
git commit -m "Initial AWS voting app GitOps project"
git remote add origin https://github.com/OWNER/REPO.git
git push -u origin main
```

Before triggering CI, make sure `upstream/vote/Dockerfile`, `upstream/result/Dockerfile` and `upstream/worker/Dockerfile` are committed, together with the imported application source and its license. A starter-only GitHub checkout cannot build the app. Use your normal Git authentication, e.g. GitHub CLI or credential manager. Do not include a token in the remote URL. Check Actions > Project 29 AWS CI and GitOps (Docker Hub). The first run should build all 3 images, run the Compose/SQL smoke test, authenticate to Docker Hub, push all images and commit image tags to k8s/kustomization.yaml. Docker Hub image tags equal the **source commit SHA**, not the subsequent GitOps commit. The workflow refuses to overwrite a newer main commit. If main changes mid-run, rerun CI for the newest main commit using workflow_dispatch.

```bash
git pull --ff-only
cat k8s/kustomization.yaml
# Inspect published tags in Docker Hub or use an image reference from:
kubectl kustomize k8s | grep 'image:'
```

**Checkpoint:** No replace-me.invalid or bootstrap image tags should remain. Inspect the Actions log for a green build/test/publish and update-gitops job. No EKS cluster is needed yet. Source SHA tags are used rather than latest. Docker Hub default tags can be overwritten; rerunning a SHA may replace its image. Keep earlier tags for rollback, or configure registry-enforced immutability where supported.

## Phase 4 — Create EKS (2–3 hours)

This is the first costly long-running resource. In AWS Billing, create an AWS Budget alert and review account credits and EKS/EC2 quotas before creating.

```bash
cp infra/eks.example.yaml infra/eks.local.yaml
```

Edit `infra/eks.local.yaml`: replace REPLACE_WITH_YOUR_PUBLIC_IPV4/32 with the current public IPv4 CIDR of the machine that will run kubectl (not its private LAN IP). Keep /32 for a single address. Never use 0.0.0.0/0. This config is ignored by Git. If your public IP changes, update the cluster endpoint CIDRs through an authorized AWS console session. The private EKS endpoint stays enabled so nodes reach the API internally.

```bash
eksctl create cluster -f infra/eks.local.yaml
aws eks update-kubeconfig --name project29-eks --region ap-south-1 --alias project29
kubectl --context project29 get nodes -o wide
kubectl --context project29 get pods -A
```

Provisioning can take 20–40+ minutes. EKS uses its managed control plane, one x86_64 t3.large managed node and gp3 root disk. NAT gateways are disabled; node is in a public subnet for outbound image pulls but has no inbound SSH rule. No public load balancer is created. Public Docker Hub images require outbound internet/DNS, not an imagePullSecret. The EKS node still needs its ordinary IAM permissions. This is a cost-conscious lab, not HA. Verify the default Kubernetes version is still in standard support before creation. If the cluster is already in extended support, delete it or use a supported version in config.

## Phase 5 — Understand the Kubernetes configuration

`k8s/app.yaml` contains five Deployments and four ClusterIP Services. Names are fixed because the app resolves Redis at redis:6379 and PostgreSQL at db:5432. Worker is not exposed because it consumes the queue internally. `k8s/kustomization.yaml` applies namespace voting and replaces the three placeholder app images with Docker Hub SHA tags.

```bash
kubectl kustomize k8s
```

Do not manually apply the workload manifest during GitOps deployment. Argo CD is its owner. The DB secret is created separately by the next script; the sample uses default postgres credentials and ephemeral emptyDir data. Do not use this sample for real data or expose it to the public internet. For production, update app code to consume secrets, use proper credentials, TLS, persistence, backups, private subnets, network policies and HA.

| Port | Purpose | Access |
|---|---|---|
| 8080 | local Compose vote | loopback |
| 8081 | local Compose results | loopback |
| 80 | vote and results container ports | ClusterIP / port-forward |
| 6379 | Redis | internal |
| 5432 | PostgreSQL | internal |
| 443 | EKS public API | authenticated, restricted client CIDR |
| 443 | Argo CD service | local kubectl tunnel only |
| 8443 | suggested local Argo CD UI tunnel | loopback |

## Phase 6 — Install Argo CD (1.5–2 hours)

```bash
bash scripts/install-argocd.sh
kubectl --context project29 get pods -n argocd
kubectl --context project29 -n argocd port-forward svc/argocd-server 8443:443
```

Open https://localhost:8443. Local Argo CD normally uses a self-signed certificate; for the disposable local admin tunnel, verify the endpoint is your own port-forward before continuing or configure a trusted certificate. Get the initial password locally in another terminal:

```bash
kubectl --context project29 -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

Sign in as admin. Change the initial password and remove the initial-secret after successful change if following Argo CD guidance. Never store the password in Git. For private GitHub repository, connect it in Argo CD Settings > Repositories using a minimally scoped read-only credential; do not put credentials in repoURL or commit them. Stable install manifest is a moving upstream release; set `ARGOCD_REF` to a reviewed release tag for repeatability.

## Phase 7 — Create GitOps Application (2–3 hours)

After CI has published images, pull the updated GitOps commit.

```bash
git pull --ff-only
bash scripts/deploy-argocd-app.sh https://github.com/OWNER/REPO.git
bash scripts/verify-cluster.sh
```

Argo CD watches Git main / k8s, renders Kustomize, and applies the desired state to the voting namespace inside the same EKS cluster. Automated sync, pruning and self-healing are enabled for this isolated lab. Git is the source of truth.

Use separate terminals for the two frontends:

```bash
kubectl --context project29 -n voting port-forward svc/vote 8080:80
kubectl --context project29 -n voting port-forward svc/result 8081:80
```

Open localhost:8080 to cast a vote and localhost:8081 to inspect the result. If running the port-forwards on EC2, SSH-forward these local ports (and 8443 for Argo CD) to your laptop as in Phase 1. Stop local Compose first to avoid port conflicts.

## Phase 8 — Verify CI/CD and rollback (2–2.5 hours)

1. Screenshot voting and result frontends, Docker Hub repos/tags, EKS node readiness and Argo CD Synced/Healthy.
2. Submit a vote. Verify worker updated SQL:
   ```bash
   kubectl --context project29 -n voting exec deploy/db -- psql -U postgres -d postgres -c 'SELECT COUNT(*) FROM votes;'
   ```
3. Change the existing voting option labels in upstream/vote/app.py (e.g. Cats/Dogs to Tea/Coffee); commit and push to main.
   ```bash
   git add upstream/vote/app.py
   git commit -m "Change voting option labels"
   git push
   ```
4. Watch Actions build, test, publish and commit SHA-tagged images. Watch Argo CD sync, then run `bash scripts/verify-cluster.sh`.
5. Confirm the UI reflects the changed labels (refresh browser after rollout) and image tags match the source commit.
6. Rollback: pull main; identify the GitOps commit that deployed the new SHA using `git log --oneline -- k8s/kustomization.yaml`. Revert that specific deployment commit and push, rather than changing live pods:
   ```bash
   git pull --ff-only
   git revert <GITOPS_COMMIT_TO_REVERT>
   git push
   ```
   The revert alters only k8s/ and will not trigger the build workflow. Argo CD should reconcile the old image tags. This rolls back deployed image versions, **not** the Git source code or database state. Ensure prior Docker Hub images still exist. If you then trigger another build, the current source code will be published again.
7. Take rollback evidence, note any errors and fixes. Do not claim results you did not actually validate.

## Troubleshooting

| Symptom | Checks |
|---|---|
| Docker Hub login denied | DOCKERHUB_USERNAME variable, DOCKERHUB_TOKEN secret, token expiry and permissions |
| Docker Hub push denied | check username, three repositories and token Read & Write permissions |
| ImagePullBackOff | Docker Hub SHA exists, repo is public, node outbound internet/DNS and rate limits, describe pod |
| CrashLoopBackOff worker | inspect worker logs; confirm Redis/db services; verify Postgres sample user/password |
| Pending or init pods | describe pod; wait for DB/Redis readiness; node capacity; inspect pod events |
| Argo CD OutOfSync | repo URL, main branch, k8s path, private repo authentication; inspect app status |
| GitOps update failed | check repository Actions write access and branch protection; rerun for latest main; never force push |
| Endpoint connection timeout | public client IP changed or CIDR wrong; update allowed CIDR; check AWS CLI identity |
| No database persistence | expected for emptyDir on pod replacement; add EBS CSI PVC and appropriate credentials in a separate production-oriented upgrade |
| Port already in use | stop local Compose or use alternate port-forward local port |
| EKS provisioning fails | inspect CloudFormation stack events and quotas; don't blindly retry before cleanup |

```bash
kubectl --context project29 -n voting get events --sort-by=.lastTimestamp
kubectl --context project29 -n voting describe pod POD_NAME
kubectl --context project29 -n voting logs deploy/worker
kubectl --context project29 -n argocd describe application project29-voting
```

## Phase 9 — Resume evidence and cleanup (1–1.5 hours)

Save your own screenshots and a short summary with architecture, service ports, CI path, IAM, GitOps code, rollback and lessons learned. Sample resume bullet (only after verification): "Implemented an AWS EKS GitOps microservices pipeline with GitHub Actions and Docker Hub, validating automatic Argo CD sync and rollback."

Delete AWS resources when done. The cleanup script removes the named EKS cluster and requires explicit typed confirmation. It does not delete registry or unrelated IAM resources. Do not use it if the cluster existed before this project or contains other workloads. Remove unneeded Docker Hub demo images and revoke the token separately.

```bash
bash scripts/cleanup.sh
```

If you have not created EKS or cleanup partially failed, delete the specific project-owned resources through the AWS console; do not create a cluster just to delete it. Inspect CloudFormation, EC2, EBS, VPC, public IPv4, load balancers and Billing for leftover items. Billing may lag. Local `docker compose down -v` removes your sample local votes.

## Validation scope and known limitations

This package is a starter overlay. The authoring environment could not clone GitHub application sources (certificate/network limitation) and did not have Docker, kubectl or AWS account access, so live container build, EKS deployment and CI runs were not performed. Static checks validate YAML structure, Kubernetes selectors and ports, GitOps update behavior, and shell syntax. See tests/ and VALIDATION.md. The first local smoke test is mandatory before deployment. Use GitHub's default Actions runner versions judiciously; action major tags and Argo CD stable are moving references. Pin audited commit SHAs/release tags before production use. The upstream source ref defaults to main, so record or supply a known commit to reproduce the exact source.

## Official reference links

- Project README: https://github.com/NotHarshhaa/DevOps-Projects/tree/master/DevOps-Project-29
- Application: https://github.com/dockersamples/example-voting-app
- AWS EKS setup: https://docs.aws.amazon.com/eks/latest/eksctl/creating-and-managing-clusters.html
- EKS endpoint access: https://docs.aws.amazon.com/eks/latest/eksctl/vpc-cluster-access.html
- Docker Hub access tokens: https://docs.docker.com/security/access-tokens/personal-access-tokens/
- Docker Hub usage: https://docs.docker.com/docker-hub/usage/
- Argo CD: https://argo-cd.readthedocs.io/en/stable/getting_started/
