#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
namespace="${1:-}"
tag="${2:-}"
[[ "$namespace" =~ ^[a-z0-9][a-z0-9_-]{1,38}$ ]] || { echo "Invalid Docker Hub namespace"; exit 2; }
[[ "$tag" =~ ^[a-f0-9]{40}$ ]] || { echo "Expected 40-character Git commit SHA"; exit 2; }
cat > k8s/kustomization.yaml <<YAML
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: voting
resources:
  - app.yaml
images:
  - name: voting-vote
    newName: docker.io/$namespace/vottingapp-vote
    newTag: "$tag"
  - name: voting-result
    newName: docker.io/$namespace/vottingapp-result
    newTag: "$tag"
  - name: voting-worker
    newName: docker.io/$namespace/vottingapp-worker
    newTag: "$tag"
YAML
