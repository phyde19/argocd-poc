#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="hello-argocd"

echo "=== hello-argocd teardown ==="
echo ""

if ! oc whoami &>/dev/null; then
  echo "ERROR: not logged into an OpenShift cluster. Run 'oc login' first."
  exit 1
fi

echo "This will delete the entire '$NAMESPACE' project and all resources in it."
read -rp "Continue? [y/N] " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
  echo "Aborted."
  exit 0
fi

echo ""
echo "Deleting project '$NAMESPACE'..."
oc delete project "$NAMESPACE" --wait=true
echo ""
echo "Done. Project '$NAMESPACE' removed."
