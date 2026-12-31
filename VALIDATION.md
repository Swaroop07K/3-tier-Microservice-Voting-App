# Validation report

**Status: offline checks passed. Live deployment not performed.**

## Run locally

Install PyYAML in an isolated Python environment if needed, then:

```bash
python3 -m unittest discover -s tests -v
```

## Offline results

- PASS: all YAML files parse.
- PASS: every Bash script passes bash -n.
- PASS: all five workload selectors and four internal Service targets correspond.
- PASS: Compose build paths, loopback bindings and CI job permissions/dependencies.
- PASS: image writer creates correct Docker Hub names and full SHA tags; rejects invalid input without replacing existing config.
- PASS: EKS example and Argo CD application settings.
- PASS: all GitHub Actions inline shell snippets pass bash -n.

## Required runtime tests

1. Import the original Docker Samples source and record its commit. (Authoring environment GitHub TLS/network prevented cloning.)
2. Build all images and pass the Compose HTTP-to-database smoke test.
3. Run GitHub Actions with the Docker Hub token and confirm image pushes and GitOps commit.
4. Create EKS cluster, inspect node IAM permissions and readiness, install Argo CD.
5. Confirm Argo CD Synced/Healthy, all five deployments available, UI vote and SQL persistence.
6. Push a source update, validate new SHA and updated UI, then revert the GitOps commit and validate rollback.
7. Clean up owned AWS resources and check billing.

No AWS API calls or resource creation were executed in the authoring environment. This is not a production-hardened or runtime-certified package.
