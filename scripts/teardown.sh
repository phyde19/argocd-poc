#!/usr/bin/env bash
set -euo pipefail

# ---------------------------------------------------------------
# Set this to match the namespace you deployed into
NAMESPACE="${APP_NAMESPACE:?Set APP_NAMESPACE before running (e.g. export APP_NAMESPACE=my-project)}"
# ---------------------------------------------------------------

echo "=== hello-argocd teardown ==="
echo ""

if ! oc whoami &>/dev/null; then
  echo "ERROR: not logged into an OpenShift cluster. Run 'oc login' first."
  exit 1
fi

echo "This will delete hello-argocd resources from '$NAMESPACE' (the namespace itself is NOT deleted)."
read -rp "Continue? [y/N] " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
  echo "Aborted."
  exit 0
fi

echo ""
echo "Deleting resources..."
oc delete route hello-argocd -n "$NAMESPACE" --ignore-not-found
oc delete service hello-argocd -n "$NAMESPACE" --ignore-not-found
oc delete deployment hello-argocd -n "$NAMESPACE" --ignore-not-found
oc delete configmap hello-argocd-html -n "$NAMESPACE" --ignore-not-found
echo ""
echo "Done. Resources removed from '$NAMESPACE'."
