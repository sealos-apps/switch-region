#!/usr/bin/env bash
set -euo pipefail

timestamp() {
  date +"%Y-%m-%d %T"
}

info() {
  echo "INFO [$(timestamp)] >> $*"
}

warn() {
  echo "WARN [$(timestamp)] >> $*" >&2
}

error() {
  echo "ERROR [$(timestamp)] >> $*" >&2
  exit 1
}

get_cm_value() {
  local namespace="$1"
  local name="$2"
  local key="$3"

  kubectl get configmap "$name" -n "$namespace" -o "jsonpath={.data.${key}}" 2>/dev/null || true
}

get_resource_value() {
  local kind="$1"
  local name="$2"
  local namespace="$3"
  local jsonpath="$4"

  kubectl get "$kind" "$name" -n "$namespace" -o "jsonpath=${jsonpath}" 2>/dev/null || true
}

ensure_safe_to_adopt() {
  local kind="$1"
  local name="$2"
  local namespace="$3"
  local release_name
  local release_namespace
  local legacy_app
  local app_name
  local backend_service
  local runtime_config

  release_name="$(get_resource_value "$kind" "$name" "$namespace" "{.metadata.annotations.meta\\.helm\\.sh/release-name}")"
  release_namespace="$(get_resource_value "$kind" "$name" "$namespace" "{.metadata.annotations.meta\\.helm\\.sh/release-namespace}")"

  if [ -n "$release_name" ] && [ "$release_name" != "$RELEASE_NAME" ]; then
    error "$kind/$name is already owned by Helm release $release_name"
  fi

  if [ -n "$release_namespace" ] && [ "$release_namespace" != "$RELEASE_NAMESPACE" ]; then
    error "$kind/$name is already owned by Helm namespace $release_namespace"
  fi

  case "$kind" in
    deployment|service)
      legacy_app="$(get_resource_value "$kind" "$name" "$namespace" "{.metadata.labels.app}")"
      app_name="$(get_resource_value "$kind" "$name" "$namespace" "{.metadata.labels.app\\.kubernetes\\.io/name}")"
      if [ "$legacy_app" != "desktop-switch-region" ] && [ "$app_name" != "switch-region" ]; then
        error "$kind/$name does not look like a switch-region resource; refusing to adopt"
      fi
      ;;
    ingress)
      backend_service="$(get_resource_value "$kind" "$name" "$namespace" "{.spec.rules[0].http.paths[0].backend.service.name}")"
      if [ "$backend_service" != "desktop-switch-region" ]; then
        error "$kind/$name does not route to desktop-switch-region; refusing to adopt"
      fi
      ;;
    configmap)
      runtime_config="$(get_resource_value "$kind" "$name" "$namespace" "{.data.runtime-config\\.js}")"
      if [ -z "$runtime_config" ]; then
        error "$kind/$name does not contain runtime-config.js; refusing to adopt"
      fi
      ;;
  esac
}

adopt_resource_for_helm() {
  local kind="$1"
  local name="$2"
  local namespace="$3"

  kubectl get "$kind" "$name" -n "$namespace" >/dev/null 2>&1 || return 0
  ensure_safe_to_adopt "$kind" "$name" "$namespace"
  kubectl label "$kind" "$name" -n "$namespace" app.kubernetes.io/managed-by=Helm --overwrite >/dev/null
  kubectl annotate "$kind" "$name" -n "$namespace" \
    meta.helm.sh/release-name="$RELEASE_NAME" \
    meta.helm.sh/release-namespace="$RELEASE_NAMESPACE" \
    --overwrite >/dev/null
}

append_app_values() {
  local values_dir="$1"
  local values_file

  [ -d "$values_dir" ] || return 0

  while IFS= read -r values_file; do
    [ -n "$values_file" ] || continue
    HELM_VALUES_ARGS+=("-f" "$values_file")
  done < <(find "$values_dir" -maxdepth 1 -type f -name '*-values.yaml' | sort)
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RELEASE_NAME=${RELEASE_NAME:-"desktop-switch-region"}
RELEASE_NAMESPACE=${RELEASE_NAMESPACE:-"sealos"}
CHART_PATH=${CHART_PATH:-"${SCRIPT_DIR}/charts/switch-region"}
PACKAGED_APP_VALUES_FILE=${PACKAGED_APP_VALUES_FILE:-"${CHART_PATH}/switch-region-values.yaml"}
APP_VALUES_DIR=${APP_VALUES_DIR:-"/root/.sealos/cloud/values/apps/switch-region"}
SEALOS_SYSTEM_NS=${SEALOS_SYSTEM_NS:-"sealos-system"}
SEALOS_CONFIG_CM=${SEALOS_CONFIG_CM:-"sealos-config"}
HELM_OPTS=${HELM_OPTS:-""}

[ -d "$CHART_PATH" ] || error "chart directory not found: ${CHART_PATH}"
[ -f "$PACKAGED_APP_VALUES_FILE" ] || error "packaged values file not found: ${PACKAGED_APP_VALUES_FILE}"

for cmd in helm kubectl find sort mkdir cp; do
  command -v "$cmd" >/dev/null 2>&1 || error "missing required command: ${cmd}"
done

CLOUD_DOMAIN="${SEALOS_CLOUD_DOMAIN:-${cloudDomain:-}}"
if [ -z "$CLOUD_DOMAIN" ]; then
  CLOUD_DOMAIN="$(get_cm_value "$SEALOS_SYSTEM_NS" "$SEALOS_CONFIG_CM" cloudDomain)"
fi
CLOUD_DOMAIN="${CLOUD_DOMAIN:-127.0.0.1.nip.io}"

SEALOS_CLOUD_PORT="${SEALOS_CLOUD_PORT:-${cloudPort:-$(get_cm_value "$SEALOS_SYSTEM_NS" "$SEALOS_CONFIG_CM" cloudPort)}}"
SEALOS_HTTP_PORT="${SEALOS_HTTP_PORT:-${httpPort:-$(get_cm_value "$SEALOS_SYSTEM_NS" "$SEALOS_CONFIG_CM" httpPort)}}"
SEALOS_DISABLE_HTTPS="${SEALOS_DISABLE_HTTPS:-${disableHttps:-$(get_cm_value "$SEALOS_SYSTEM_NS" "$SEALOS_CONFIG_CM" disableHttps)}}"
SEALOS_DISABLE_HTTPS="${SEALOS_DISABLE_HTTPS:-false}"
SEALOS_CERT_SECRET_NAME="${SEALOS_CERT_SECRET_NAME:-${certSecretName:-$(get_cm_value "$SEALOS_SYSTEM_NS" "$SEALOS_CONFIG_CM" certSecretName)}}"
SEALOS_CERT_SECRET_NAME="${SEALOS_CERT_SECRET_NAME:-wildcard-cert}"

mkdir -p "$APP_VALUES_DIR"
if [ ! -f "${APP_VALUES_DIR}/switch-region-values.yaml" ]; then
  cp -f "$PACKAGED_APP_VALUES_FILE" "${APP_VALUES_DIR}/switch-region-values.yaml"
  info "Generated default user values at ${APP_VALUES_DIR}/switch-region-values.yaml"
fi

HELM_VALUES_ARGS=()
append_app_values "$APP_VALUES_DIR"

HELM_COMMON_ARGS=(
  "--set-string" "cloudDomain=${CLOUD_DOMAIN}"
  "--set-string" "cloudPort=${SEALOS_CLOUD_PORT}"
  "--set-string" "httpPort=${SEALOS_HTTP_PORT}"
  "--set" "disableHttps=${SEALOS_DISABLE_HTTPS}"
  "--set-string" "certSecretName=${SEALOS_CERT_SECRET_NAME}"
)

info "Preparing release=${RELEASE_NAME}, namespace=${RELEASE_NAMESPACE}, chart=${CHART_PATH}"
adopt_resource_for_helm deployment desktop-switch-region "$RELEASE_NAMESPACE"
adopt_resource_for_helm service desktop-switch-region "$RELEASE_NAMESPACE"
adopt_resource_for_helm ingress desktop-switch-region "$RELEASE_NAMESPACE"
adopt_resource_for_helm configmap desktop-switch-region "$RELEASE_NAMESPACE"

# shellcheck disable=SC2086
helm upgrade -i "$RELEASE_NAME" "$CHART_PATH" -n "$RELEASE_NAMESPACE" --create-namespace \
  "${HELM_VALUES_ARGS[@]}" \
  "${HELM_COMMON_ARGS[@]}" \
  ${HELM_OPTS}
