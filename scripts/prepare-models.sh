#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

readonly MODELS="${MODELS_ROOT:-/var/home/bazzite/models}"
readonly TARGET_REPO="${MUSE_MODEL_REPO:-meta-models/Muse-Glimmer-30B}"
readonly DRAFT_REPO="${MUSE_DRAFT_MODEL_REPO:-meta-models/Muse-Glimmer-30B-assistant}"
mode="${1:-assistant}"

command -v hf >/dev/null || {
  echo "The Hugging Face 'hf' CLI is required." >&2
  echo "Install it or download ${DRAFT_REPO} into ${MODELS}/Muse-Glimmer-30B-assistant." >&2
  exit 1
}
mkdir -p "${MODELS}"

download() {
  local repo="$1"
  local destination="$2"
  echo "Downloading ${repo} to ${destination}"
  hf download "${repo}" --local-dir "${destination}"
}

case "${mode}" in
  assistant)
    download "${DRAFT_REPO}" "${MODELS}/Muse-Glimmer-30B-assistant"
    ;;
  target)
    download "${TARGET_REPO}" "${MODELS}/Muse-Glimmer-30B"
    ;;
  all)
    download "${TARGET_REPO}" "${MODELS}/Muse-Glimmer-30B"
    download "${DRAFT_REPO}" "${MODELS}/Muse-Glimmer-30B-assistant"
    ;;
  *)
    echo "Usage: $0 [assistant|target|all]" >&2
    exit 2
    ;;
esac
