#!/usr/bin/env bash
set -euo pipefail

# ---------------------------------------------------------------
# Set this to your existing OpenShift project/namespace for the app
NAMESPACE="${APP_NAMESPACE:?Set APP_NAMESPACE before running (e.g. export APP_NAMESPACE=my-project)}"
# ---------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MANIFESTS_DIR="$SCRIPT_DIR/../manifests"

echo "=== hello-argocd manual deploy ==="
echo ""

if ! oc whoami &>/dev/null; then
  echo "ERROR: not logged into an OpenShift cluster. Run 'oc login' first."
  exit 1
fi
echo "Cluster:   $(oc whoami --show-server)"
echo "User:      $(oc whoami)"
echo "Namespace: $NAMESPACE"
echo ""

if ! oc get project "$NAMESPACE" &>/dev/null; then
  echo "ERROR: project '$NAMESPACE' does not exist. Ask your cluster admin to create it."
  exit 1
fi

echo "Applying configmap..."
oc apply -f "$MANIFESTS_DIR/configmap.yaml" -n "$NAMESPACE"

echo "Applying deployment..."
oc apply -f "$MANIFESTS_DIR/deployment.yaml" -n "$NAMESPACE"

echo "Applying service..."
oc apply -f "$MANIFESTS_DIR/service.yaml" -n "$NAMESPACE"

echo "Applying route..."
oc apply -f "$MANIFESTS_DIR/route.yaml" -n "$NAMESPACE"
echo ""

echo "Waiting for deployment to roll out (timeout 120s)..."
oc rollout status deployment/hello-argocd -n "$NAMESPACE" --timeout=120s
echo ""

echo "=== Status ==="
oc get pods -n "$NAMESPACE"
echo ""

ROUTE_HOST=$(oc get route hello-argocd -n "$NAMESPACE" -o jsonpath='{.spec.host}' 2>/dev/null || true)
if [ -n "$ROUTE_HOST" ]; then
  echo "Route: https://$ROUTE_HOST"
  echo ""
  echo "Testing endpoint..."
  HTTP_CODE=$(curl -sk -o /dev/null -w '%{http_code}' "https://$ROUTE_HOST" || true)
  if [ "$HTTP_CODE" = "200" ]; then
    echo "SUCCESS — got HTTP 200. Open https://$ROUTE_HOST in your browser."
  else
    echo "WARNING — got HTTP $HTTP_CODE. Pod may still be starting, try again in a few seconds."
  fi
else
  echo "WARNING: could not read route host. Check 'oc get route -n $NAMESPACE'."
fi
