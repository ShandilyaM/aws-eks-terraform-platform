#!/usr/bin/env bash
###############################################################################
# install-observability.sh
#
# Idempotent installer for kube-prometheus-stack into the `monitoring`
# namespace. Re-running upgrades the release.
###############################################################################
set -euo pipefail

NAMESPACE="${NAMESPACE:-monitoring}"
RELEASE="${RELEASE:-kube-prometheus-stack}"
CHART_VERSION="${CHART_VERSION:-60.4.0}"
VALUES_FILE="${VALUES_FILE:-$(dirname "$0")/kube-prometheus-stack-values.yaml}"
GRAFANA_ADMIN_PASSWORD="${GRAFANA_ADMIN_PASSWORD:-}"

require() {
  command -v "$1" >/dev/null 2>&1 || { echo "ERROR: '$1' is required but not on PATH." >&2; exit 1; }
}

require helm
require kubectl

if [[ ! -f "$VALUES_FILE" ]]; then
  echo "ERROR: values file not found: $VALUES_FILE" >&2
  exit 1
fi

echo "==> Adding Helm repos"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update prometheus-community >/dev/null

echo "==> Ensuring namespace '$NAMESPACE' exists"
kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || kubectl create namespace "$NAMESPACE"

echo "==> Ensuring grafana-admin secret exists"
if ! kubectl -n "$NAMESPACE" get secret grafana-admin >/dev/null 2>&1; then
  if [[ -z "$GRAFANA_ADMIN_PASSWORD" ]]; then
    GRAFANA_ADMIN_PASSWORD="$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)"
    echo "    generated random Grafana admin password (set GRAFANA_ADMIN_PASSWORD to override):"
    echo "    $GRAFANA_ADMIN_PASSWORD"
  fi
  kubectl -n "$NAMESPACE" create secret generic grafana-admin \
    --from-literal=admin-user=admin \
    --from-literal=admin-password="$GRAFANA_ADMIN_PASSWORD"
else
  echo "    grafana-admin already exists, leaving it alone"
fi

echo "==> Installing/upgrading $RELEASE (chart version $CHART_VERSION)"
helm upgrade --install "$RELEASE" prometheus-community/kube-prometheus-stack \
  --namespace "$NAMESPACE" \
  --version "$CHART_VERSION" \
  --values "$VALUES_FILE" \
  --wait \
  --timeout 10m

echo
echo "==> Done. Useful next steps:"
echo "    kubectl -n $NAMESPACE get pods"
echo "    kubectl -n $NAMESPACE port-forward svc/$RELEASE-grafana 3000:80"
echo "    kubectl -n $NAMESPACE port-forward svc/$RELEASE-prometheus 9090:9090"
