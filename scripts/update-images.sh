#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
registry="${1:-}"
tag="${2:-}"
[[ "$registry" =~ ^[0-9]{12}\.dkr\.ecr\.ap-south-1\.amazonaws\.com$ ]] || { echo "Invalid Mumbai ECR registry"; exit 2; }
[[ "$tag" =~ ^[a-f0-9]{40}$ ]] || { echo "Expected 40-character Git commit SHA"; exit 2; }
cat > k8s/kustomization.yaml <<YAML
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: voting
resources:
  - app.yaml
images:
  - name: voting-vote
    newName: $registry/project29/vote
    newTag: "$tag"
  - name: voting-result
    newName: $registry/project29/result
    newTag: "$tag"
  - name: voting-worker
    newName: $registry/project29/worker
    newTag: "$tag"
YAML
