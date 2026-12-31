#!/usr/bin/env bash
set -euo pipefail
region=ap-south-1
cluster=project29-eks
account="$(aws sts get-caller-identity --query Account --output text)"
echo "AWS account $account | $region | $cluster"
echo "This will DELETE the named EKS cluster."
echo "Cluster workloads and sample votes will be lost. Docker Hub repositories and unrelated IAM resources will not be deleted."
read -r -p "Type DELETE-PROJECT29 to proceed: " confirm
[[ "$confirm" == DELETE-PROJECT29 ]] || { echo "Aborted"; exit 1; }
# Fail closed if cluster deletion errors. Check AWS console manually if provisioning was partial.
eksctl delete cluster --name "$cluster" --region "$region" --wait
echo 'Check CloudFormation, EC2, EBS, VPC, ELB, public IPv4 and Billing for residual resources.'
echo 'Review Docker Hub demo images separately; revoke the CI token when finished.'
