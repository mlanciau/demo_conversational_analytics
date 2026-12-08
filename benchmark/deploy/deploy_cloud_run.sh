#!/usr/bin/env bash
# Deploy the Looker & Dataplex MCP Toolboxes + Conversational Analytics Apps (v1, v2, v3, v4) to Cloud Run.
#
# Prerequisites (run once per GCP project after confirming permissions):
#   1. gcloud auth login
#   2. Enable APIs: run.googleapis.com, cloudbuild.googleapis.com,
#      artifactregistry.googleapis.com, aiplatform.googleapis.com,
#      geminidataanalytics.googleapis.com, dataplex.googleapis.com, secretmanager.googleapis.com
#   3. Create an Artifact Registry Docker repo (default: `ca-demo`):
#      gcloud artifacts repositories create ca-demo --repository-format=docker \
#        --location="${REGION}" --project="${PROJECT_ID}" --quiet
#   4. Store Looker API3 credentials in Secret Manager (recommended):
#      printf '%s' "$LOOKER_CLIENT_ID" | gcloud secrets create looker-client-id --data-file=- --project="${PROJECT_ID}" --quiet
#      printf '%s' "$LOOKER_CLIENT_SECRET" | gcloud secrets create looker-client-secret --data-file=- --project="${PROJECT_ID}" --quiet
#   5. Grant runtime service account roles: roles/aiplatform.user,
#      roles/geminidataanalytics.dataAgentUser, roles/secretmanager.secretAccessor,
#      and roles/run.invoker on `btc-looker-mcp-toolbox`.
#
# Usage:
#   PROJECT_ID=mlanciau-looker-project REGION=us-central1 ./benchmark/deploy/deploy_cloud_run.sh --dry-run
#   PROJECT_ID=mlanciau-looker-project REGION=us-central1 ./benchmark/deploy/deploy_cloud_run.sh --target all

set -euo pipefail

export CLOUDSDK_CORE_INTERACTIVE_UX_STYLE=OFF

PROJECT_ID="${PROJECT_ID:-mlanciau-looker-project}"
REGION="${REGION:-us-central1}"
AR_REPO="${AR_REPO:-ca-demo}"
LOOKER_BASE_URL="${LOOKER_BASE_URL:-https://a368ab02-44d7-4635-97f8-238a0f549cb9.looker.app}"
GEMINI_MODEL="${GEMINI_MODEL:-gemini-2.5-flash}"
TOOLBOX_IMAGE="${TOOLBOX_IMAGE:-us-central1-docker.pkg.dev/database-toolbox/toolbox/toolbox:latest}"
LOOKER_CLIENT_ID_SECRET="${LOOKER_CLIENT_ID_SECRET:-looker-client-id:latest}"
LOOKER_CLIENT_SECRET_SECRET="${LOOKER_CLIENT_SECRET_SECRET:-looker-client-secret:latest}"
ALLOW_UNAUTHENTICATED="${ALLOW_UNAUTHENTICATED:-false}"
RUNTIME_SA="${RUNTIME_SA:-}"

TARGET="all"
DRY_RUN=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--target all|toolbox|dataplex_toolbox|ca_app|mcp_app|adk_app|kc_ca_app] [--dry-run]" >&2
      exit 1
      ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

AUTH_FLAG="--no-allow-unauthenticated"
if [[ "${ALLOW_UNAUTHENTICATED}" == "true" ]]; then
  AUTH_FLAG="--allow-unauthenticated"
fi

SA_FLAGS=()
if [[ -n "${RUNTIME_SA}" ]]; then
  SA_FLAGS+=(--service-account="${RUNTIME_SA}")
fi

run_cmd() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    printf '[DRY-RUN]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

deploy_toolbox() {
  echo "==> Deploying Looker MCP Toolbox (--prebuilt=looker) to Cloud Run..."
  run_cmd gcloud run deploy btc-looker-mcp-toolbox \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --image="${TOOLBOX_IMAGE}" \
    --args="--prebuilt=looker,--address=0.0.0.0,--port=8080" \
    --port=8080 \
    --memory=1Gi \
    --cpu=1 \
    --min-instances=0 \
    --max-instances=4 \
    --set-env-vars="LOOKER_BASE_URL=${LOOKER_BASE_URL}" \
    --set-secrets="LOOKER_CLIENT_ID=${LOOKER_CLIENT_ID_SECRET},LOOKER_CLIENT_SECRET=${LOOKER_CLIENT_SECRET_SECRET}" \
    --no-allow-unauthenticated \
    "${SA_FLAGS[@]}" \
    --quiet
}

resolve_toolbox_url() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    echo "https://btc-looker-mcp-toolbox-dry-run.run.app"
    return
  fi
  gcloud run services describe btc-looker-mcp-toolbox \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --format="value(status.url)" \
    --quiet
}

build_app_image() {
  local dockerfile="$1"
  local image="$2"
  run_cmd gcloud builds submit "." \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --config="deploy/cloudbuild.yaml" \
    --substitutions="_DOCKERFILE=${dockerfile},_IMAGE=${image}" \
    --quiet
}

deploy_ca_app() {
  local image="${REGION}-docker.pkg.dev/${PROJECT_ID}/${AR_REPO}/btc-ca-app:latest"
  echo "==> Building & deploying App v1 (Conversational Analytics API)..."
  build_app_image "ca_app/Dockerfile" "${image}"
  run_cmd gcloud run deploy btc-ca-app-v1 \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --image="${image}" \
    --port=8080 \
    --memory=1Gi \
    --cpu=1 \
    --min-instances=0 \
    --max-instances=4 \
    --set-env-vars="GCP_PROJECT_ID=${PROJECT_ID},GCP_LOCATION=global,LOOKER_INSTANCE_URI=${LOOKER_BASE_URL},LOOKER_ENABLE_DEV_MODE=false" \
    --set-secrets="LOOKER_CLIENT_ID=${LOOKER_CLIENT_ID_SECRET},LOOKER_CLIENT_SECRET=${LOOKER_CLIENT_SECRET_SECRET}" \
    "${AUTH_FLAG}" \
    "${SA_FLAGS[@]}" \
    --quiet
}

deploy_mcp_app() {
  local toolbox_url
  toolbox_url="$(resolve_toolbox_url)"
  local image="${REGION}-docker.pkg.dev/${PROJECT_ID}/${AR_REPO}/btc-mcp-app:latest"
  echo "==> Building & deploying App v2 (Gemini + Looker MCP Toolbox)..."
  build_app_image "mcp_app/Dockerfile" "${image}"
  run_cmd gcloud run deploy btc-mcp-app-v2 \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --image="${image}" \
    --port=8080 \
    --memory=1Gi \
    --cpu=1 \
    --min-instances=0 \
    --max-instances=4 \
    --set-env-vars="GOOGLE_GENAI_USE_VERTEXAI=true,GOOGLE_CLOUD_PROJECT=${PROJECT_ID},GOOGLE_CLOUD_LOCATION=${REGION},GEMINI_MODEL=${GEMINI_MODEL},LOOKER_MCP_URL=${toolbox_url}/mcp,MCP_USE_CLOUD_RUN_ID_TOKEN=true" \
    "${AUTH_FLAG}" \
    "${SA_FLAGS[@]}" \
    --quiet
}

deploy_adk_app() {
  local toolbox_url
  toolbox_url="$(resolve_toolbox_url)"
  local image="${REGION}-docker.pkg.dev/${PROJECT_ID}/${AR_REPO}/btc-adk-app:latest"
  echo "==> Building & deploying App v3 (Multi-Agent Google ADK + Looker MCP)..."
  build_app_image "adk_app/Dockerfile" "${image}"
  run_cmd gcloud run deploy btc-adk-app-v3 \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --image="${image}" \
    --port=8080 \
    --memory=2Gi \
    --cpu=2 \
    --min-instances=0 \
    --max-instances=4 \
    --set-env-vars="GOOGLE_GENAI_USE_VERTEXAI=TRUE,GOOGLE_CLOUD_PROJECT=${PROJECT_ID},GOOGLE_CLOUD_LOCATION=${REGION},ADK_MODEL=${GEMINI_MODEL},LOOKER_MCP_URL=${toolbox_url}/mcp,MCP_USE_CLOUD_RUN_ID_TOKEN=true" \
    "${AUTH_FLAG}" \
    "${SA_FLAGS[@]}" \
    --quiet
}

deploy_dataplex_toolbox() {
  echo "==> Deploying Dataplex Knowledge Catalog MCP Toolbox (--prebuilt=dataplex) to Cloud Run..."
  run_cmd gcloud run deploy btc-dataplex-mcp-toolbox \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --image="${TOOLBOX_IMAGE}" \
    --args="--prebuilt=dataplex,--address=0.0.0.0,--port=8080" \
    --port=8080 \
    --memory=1Gi \
    --cpu=1 \
    --min-instances=0 \
    --max-instances=4 \
    --set-env-vars="DATAPLEX_PROJECT=${PROJECT_ID}" \
    --no-allow-unauthenticated \
    "${SA_FLAGS[@]}" \
    --quiet
}

deploy_kc_ca_app() {
  local image="${REGION}-docker.pkg.dev/${PROJECT_ID}/${AR_REPO}/btc-kc-ca-app:latest"
  echo "==> Building & deploying App v4 (CA API + Knowledge Catalog + Looker)..."
  build_app_image "kc_ca_app/Dockerfile" "${image}"
  run_cmd gcloud run deploy btc-kc-ca-app-v4 \
    --project="${PROJECT_ID}" \
    --region="${REGION}" \
    --image="${image}" \
    --port=8080 \
    --memory=1Gi \
    --cpu=1 \
    --min-instances=0 \
    --max-instances=4 \
    --set-env-vars="GCP_PROJECT_ID=${PROJECT_ID},GCP_LOCATION=global,KC_MODE=dataplex_api,DATAPLEX_PROJECT=${PROJECT_ID},KC_GLOSSARY_ID=btc-trends-looker-glossary,LOOKER_INSTANCE_URI=${LOOKER_BASE_URL},LOOKER_ENABLE_DEV_MODE=false" \
    --set-secrets="LOOKER_CLIENT_ID=${LOOKER_CLIENT_ID_SECRET},LOOKER_CLIENT_SECRET=${LOOKER_CLIENT_SECRET_SECRET}" \
    "${AUTH_FLAG}" \
    "${SA_FLAGS[@]}" \
    --quiet
}

case "${TARGET}" in
  toolbox)          deploy_toolbox ;;
  dataplex_toolbox) deploy_dataplex_toolbox ;;
  ca_app)           deploy_ca_app ;;
  mcp_app)          deploy_mcp_app ;;
  adk_app)          deploy_adk_app ;;
  kc_ca_app)        deploy_kc_ca_app ;;
  all)
    deploy_toolbox
    deploy_dataplex_toolbox
    deploy_ca_app
    deploy_mcp_app
    deploy_adk_app
    deploy_kc_ca_app
    ;;
  *)
    echo "Invalid --target '${TARGET}'. Choose all|toolbox|dataplex_toolbox|ca_app|mcp_app|adk_app|kc_ca_app." >&2
    exit 1
    ;;
esac

echo "Done (target=${TARGET}, dry_run=${DRY_RUN})."
