#!/usr/bin/env bash
set -euo pipefail
# Use the explicit alias created by the README to avoid using a different cluster.
kubectl --context project29 get nodes
kubectl --context project29 create namespace argocd --dry-run=client -o yaml | kubectl --context project29 apply -f -
ref="${ARGOCD_REF:-stable}"
kubectl --context project29 apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/$ref/manifests/install.yaml"
kubectl --context project29 -n argocd rollout status deploy/argocd-server --timeout=600s
echo "Inspect all Argo CD pods: kubectl --context project29 get pods -n argocd"
