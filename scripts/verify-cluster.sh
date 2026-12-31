#!/usr/bin/env bash
set -euo pipefail
for name in redis db vote result worker; do
  kubectl --context project29 -n voting rollout status "deployment/$name" --timeout=300s
done
kubectl --context project29 -n voting get pods,svc -o wide
kubectl --context project29 -n voting get deploy -o custom-columns='NAME:.metadata.name,IMAGE:.spec.template.spec.containers[*].image'
kubectl --context project29 -n argocd get application project29-voting
echo 'Check Argo CD health and Synced status. Then submit a vote using the browser and run:'
echo 'kubectl --context project29 -n voting exec deploy/db -- psql -U postgres -d postgres -c "SELECT COUNT(*) FROM votes;"'
