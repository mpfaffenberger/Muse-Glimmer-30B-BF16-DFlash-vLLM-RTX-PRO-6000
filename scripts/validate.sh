#!/usr/bin/env bash
set -Eeuo pipefail

readonly ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

for script in scripts/*.sh; do
  bash -n "${script}"
done

python3 - <<'PY'
from pathlib import Path

compose = Path("compose.yaml").read_text()
env = Path(".env.example").read_text()
required = (
    "sha256:e5d90749f576f0774c1b09a1e3f38b7eabad30721027576ce0bffd37a4de1a26",
    ".runtime/overlays",
    "--tool-call-parser",
    "muse_glimmer",
    '"method":"dflash"',
    "qwen36-27b",
    "homelab-public",
    "VLLM_ALLOW_LONG_MAX_MODEL_LEN",
    "262144",
)
missing = [item for item in required if item not in compose]
if missing:
    raise SystemExit(f"compose.yaml is missing required pins/settings: {missing}")
bootstrap = Path("scripts/bootstrap-overlays.sh").read_text()
compatibility_anchors = (
    "DFlashMuseGlimmerAssistantModel",
    "encoder.output_norm_enc.",
    'getattr(target_language_model, "model", target_language_model)',
    'config["vocab_size"] = 202048',
)
missing = [item for item in compatibility_anchors if item not in bootstrap]
if missing:
    raise SystemExit(f"bootstrap is missing compatibility fixes: {missing}")
if "SERVED_MODEL_NAME=qwen3.6-27b" not in env:
    raise SystemExit("legacy served-model compatibility alias is missing")
if "MAX_MODEL_LEN=262144" not in env or "VLLM_ALLOW_LONG_MAX_MODEL_LEN=1" not in env:
    raise SystemExit("256K context defaults are missing")
PY

if command -v podman >/dev/null; then
  if command -v podman-compose >/dev/null || command -v docker-compose >/dev/null; then
    podman compose config >/dev/null
  else
    echo "Compose provider not installed; validating the primary podman-run path."
  fi
  podman network exists homelab-public || {
    echo "Missing external Podman network: homelab-public" >&2
    exit 1
  }
fi

if [[ "${CHECK_MODELS:-0}" == "1" ]]; then
  # shellcheck disable=SC1091
  [[ -f .env ]] && set -a && source .env && set +a
  models_root="${MODELS_ROOT:-/var/home/bazzite/models}"
  target="${MUSE_MODEL_PATH:-/models/Muse-Glimmer-30B}"
  draft="${MUSE_DRAFT_MODEL_PATH:-/models/Muse-Glimmer-30B-assistant}"
  for model in "${target}" "${draft}"; do
    host_path="${models_root}${model#/models}"
    [[ -d "${host_path}" ]] || {
      echo "Missing model directory: ${host_path}" >&2
      exit 1
    }
  done
  nvidia-smi >/dev/null || { echo "NVIDIA GPU is unavailable" >&2; exit 1; }
fi

echo "Validation passed."
