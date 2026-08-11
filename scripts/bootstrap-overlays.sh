#!/usr/bin/env bash
set -Eeuo pipefail

readonly ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly REPO_URL="https://github.com/xianbaoqian/vllm.git"
readonly COMMIT="99a10304dce8945119bd0b1a072297803c52a749"
readonly DEST="${ROOT}/reference-repos/vllm-pr-51655"
readonly REQUIRED=(
  vllm/model_executor/models/registry.py
  vllm/model_executor/models/interfaces.py
  vllm/model_executor/models/qwen3_dflash.py
  vllm/v1/worker/gpu/spec_decode/dflash/utils.py
  vllm/transformers_utils/config.py
  vllm/transformers_utils/configs/__init__.py
  vllm/transformers_utils/configs/muse_glimmer.py
)

command -v git >/dev/null || { echo "git is required" >&2; exit 1; }
mkdir -p "$(dirname -- "${DEST}")"

if [[ ! -d "${DEST}/.git" ]]; then
  git clone --filter=blob:none "${REPO_URL}" "${DEST}"
fi

if [[ -n "$(git -C "${DEST}" status --porcelain)" ]]; then
  echo "Overlay checkout is dirty; refusing to overwrite it: ${DEST}" >&2
  exit 1
fi

git -C "${DEST}" cat-file -e "${COMMIT}^{commit}" 2>/dev/null || \
  git -C "${DEST}" fetch --depth 1 origin "${COMMIT}"
git -C "${DEST}" checkout --detach "${COMMIT}"

for path in "${REQUIRED[@]}"; do
  [[ -f "${DEST}/${path}" ]] || {
    echo "Pinned overlay is missing ${path}" >&2
    exit 1
  }
done

echo "Muse overlays ready at ${COMMIT}"
