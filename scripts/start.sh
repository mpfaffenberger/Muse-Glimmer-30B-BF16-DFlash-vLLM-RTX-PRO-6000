#!/usr/bin/env bash
set -Eeuo pipefail

readonly ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

readonly IMAGE="${MUSE_VLLM_IMAGE:-ghcr.io/liquidgravityai/vllm-muse-glimmer@sha256:e5d90749f576f0774c1b09a1e3f38b7eabad30721027576ce0bffd37a4de1a26}"
readonly CONTAINER="${CONTAINER_NAME:-qwen36-27b}"
readonly MODELS="${MODELS_ROOT:-/var/home/bazzite/models}"
readonly TARGET="${MUSE_MODEL_PATH:-/models/Muse-Glimmer-30B}"
readonly DRAFT="${MUSE_DRAFT_MODEL_PATH:-/models/Muse-Glimmer-30B-assistant}"
readonly SERVED_NAME="${SERVED_MODEL_NAME:-qwen3.6-27b}"
readonly OVERLAYS="${ROOT}/reference-repos/vllm-pr-51655"
readonly SPEC_CONFIG="{\"model\":\"${DRAFT}\",\"method\":\"dflash\",\"num_speculative_tokens\":${DFLASH_SPEC_TOKENS:-16},\"draft_sample_method\":\"${DFLASH_SAMPLE_METHOD:-probabilistic}\"}"

CHECK_MODELS=1 "${ROOT}/scripts/validate.sh"

command=(
  podman run --detach --replace
  --name "${CONTAINER}"
  --restart unless-stopped
  --stop-timeout 120
  --network homelab-public
  --security-opt label=disable
  --device nvidia.com/gpu=all
  --ipc host
  --shm-size 16g
  --publish "${HOST_PORT:-8000}:8000"
  --env HF_HUB_OFFLINE=1
  --env TRANSFORMERS_OFFLINE=1
  --env VLLM_USE_FLASHINFER_SAMPLER=0
  --volume "${MODELS}:/models:ro"
  --volume "${OVERLAYS}/vllm/model_executor/models/registry.py:/opt/venv/lib/python3.12/site-packages/vllm/model_executor/models/registry.py:ro"
  --volume "${OVERLAYS}/vllm/model_executor/models/interfaces.py:/opt/venv/lib/python3.12/site-packages/vllm/model_executor/models/interfaces.py:ro"
  --volume "${OVERLAYS}/vllm/model_executor/models/qwen3_dflash.py:/opt/venv/lib/python3.12/site-packages/vllm/model_executor/models/qwen3_dflash.py:ro"
  --volume "${OVERLAYS}/vllm/v1/worker/gpu/spec_decode/dflash/utils.py:/opt/venv/lib/python3.12/site-packages/vllm/v1/worker/gpu/spec_decode/dflash/utils.py:ro"
  --volume "${OVERLAYS}/vllm/transformers_utils/config.py:/opt/venv/lib/python3.12/site-packages/vllm/transformers_utils/config.py:ro"
  --volume "${OVERLAYS}/vllm/transformers_utils/configs/__init__.py:/opt/venv/lib/python3.12/site-packages/vllm/transformers_utils/configs/__init__.py:ro"
  --volume "${OVERLAYS}/vllm/transformers_utils/configs/muse_glimmer.py:/opt/venv/lib/python3.12/site-packages/vllm/transformers_utils/configs/muse_glimmer.py:ro"
  "${IMAGE}"
  vllm serve "${TARGET}"
  --served-model-name "${SERVED_NAME}"
  --host 0.0.0.0
  --port 8000
  --attention-backend "${ATTENTION_BACKEND:-FLASHINFER}"
  --max-model-len "${MAX_MODEL_LEN:-131072}"
  --max-num-seqs "${MAX_NUM_SEQS:-8}"
  --gpu-memory-utilization "${GPU_MEMORY_UTILIZATION:-0.94}"
  --enable-auto-tool-choice
  --tool-call-parser muse_glimmer
  --reasoning-parser muse_glimmer
  --speculative-config "${SPEC_CONFIG}"
)

"${command[@]}"
echo "Starting ${SERVED_NAME} at http://${CONTAINER}:8000/v1"
echo "Follow startup with: make logs"
