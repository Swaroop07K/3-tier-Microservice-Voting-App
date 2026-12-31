#!/usr/bin/env bash
set -euo pipefail
# Requires GitHub's OIDC identity provider to exist in this AWS account.
repo="${1:-}"
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "Usage: bash scripts/create-ci-role.sh OWNER/REPO"; exit 2; }
account="$(aws sts get-caller-identity --query Account --output text)"
region=ap-south-1
role=project29-github-ci
provider="arn:aws:iam::$account:oidc-provider/token.actions.githubusercontent.com"
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$provider" >/dev/null || {
  echo "Create GitHub OIDC provider in IAM first: https://token.actions.githubusercontent.com / sts.amazonaws.com"; exit 1;
}
if aws iam get-role --role-name "$role" >/dev/null 2>&1; then
  echo "Role $role exists; refusing to overwrite. Inspect its trust and policy before using."; exit 1
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/trust.json" <<JSON
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Federated":"$provider"},"Action":"sts:AssumeRoleWithWebIdentity","Condition":{"StringEquals":{"token.actions.githubusercontent.com:aud":"sts.amazonaws.com","token.actions.githubusercontent.com:sub":"repo:$repo:ref:refs/heads/main"}}}]}
JSON
cat > "$tmp/policy.json" <<JSON
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"ecr:GetAuthorizationToken","Resource":"*"},{"Effect":"Allow","Action":["ecr:BatchCheckLayerAvailability","ecr:BatchGetImage","ecr:GetDownloadUrlForLayer","ecr:InitiateLayerUpload","ecr:UploadLayerPart","ecr:CompleteLayerUpload","ecr:PutImage","ecr:DescribeImages"],"Resource":["arn:aws:ecr:$region:$account:repository/project29/vote","arn:aws:ecr:$region:$account:repository/project29/result","arn:aws:ecr:$region:$account:repository/project29/worker"]}]}
JSON
aws iam create-role --role-name "$role" --assume-role-policy-document "file://$tmp/trust.json" --tags Key=Project,Value=project29 >/dev/null
aws iam put-role-policy --role-name "$role" --policy-name Project29ECRPush --policy-document "file://$tmp/policy.json"
echo "Set GitHub repository variable AWS_ROLE_ARN to arn:aws:iam::$account:role/$role"
