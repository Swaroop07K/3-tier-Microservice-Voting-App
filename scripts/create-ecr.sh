#!/usr/bin/env bash
set -euo pipefail
REGION=ap-south-1
account="$(aws sts get-caller-identity --query Account --output text)"
echo "Target AWS account: $account ($REGION)"
for service in vote result worker; do
  repo="project29/$service"
  if aws ecr describe-repositories --region "$REGION" --repository-names "$repo" >/dev/null 2>&1; then
    aws ecr describe-repositories --region "$REGION" --repository-names "$repo" --query 'repositories[0].{uri:repositoryUri,mutability:imageTagMutability}' --output table
    echo "Existing repository reused. Confirm its configuration before proceeding."
  else
    aws ecr create-repository --region "$REGION" --repository-name "$repo" \
      --image-tag-mutability IMMUTABLE --image-scanning-configuration scanOnPush=true \
      --tags Key=Project,Value=project29 --query 'repository.repositoryUri' --output text
  fi
done
