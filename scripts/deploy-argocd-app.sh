#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo="${1:-}"
[[ "$repo" =~ ^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\.git$ ]] || { echo "Usage: bash scripts/deploy-argocd-app.sh https://github.com/OWNER/REPO.git"; exit 2; }
if grep -q 'replace-me.invalid\|newTag: bootstrap' k8s/kustomization.yaml; then
  echo "CI has not published the images. Run CI and git pull --ff-only first."
  exit 1
fi
kubectl --context project29 create namespace voting --dry-run=client -o yaml | kubectl --context project29 apply -f -
echo 'Set up sample-only database credentials (not production credentials).'
kubectl --context project29 -n voting create secret generic voting-db --from-literal=username=postgres --from-literal=password=postgres --dry-run=client -o yaml | kubectl --context project29 apply -f -
sed "s|https://github.com/YOUR_GITHUB_USER/YOUR_REPO.git|$repo|" argocd/application.example.yaml | kubectl --context project29 apply -f -
