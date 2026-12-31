#!/usr/bin/env bash
set -euo pipefail
region=ap-south-1
cluster=project29-eks
account="$(aws sts get-caller-identity --query Account --output text)"
echo "AWS account $account | $region | $cluster"
echo "This will DELETE the named EKS cluster, 3 ECR repositories and project29 CI role."
echo "All images and sample votes in these resources will be lost. It does not delete any shared OIDC provider."
read -r -p "Type DELETE-PROJECT29 to proceed: " confirm
[[ "$confirm" == DELETE-PROJECT29 ]] || { echo "Aborted"; exit 1; }
# Fail closed if cluster deletion errors. Check AWS console manually if provisioning was partial.
eksctl delete cluster --name "$cluster" --region "$region" --wait
for service in vote result worker; do
  aws ecr delete-repository --region "$region" --repository-name "project29/$service" --force
done
aws iam delete-role-policy --role-name project29-github-ci --policy-name Project29ECRPush
aws iam delete-role --role-name project29-github-ci
echo 'Check CloudFormation, EC2, EBS, VPC, ELB, ECR and Billing for residual resources.'
