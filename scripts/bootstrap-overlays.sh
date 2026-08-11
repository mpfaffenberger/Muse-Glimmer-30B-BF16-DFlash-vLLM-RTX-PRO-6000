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
readonly MODELS="${MODELS_ROOT:-/var/home/bazzite/models}"
readonly DRAFT_HOST="${MODELS}/Muse-Glimmer-30B-assistant"
readonly DEST="${ROOT}/.runtime/overlays"

command -v podman >/dev/null || { echo "podman is required" >&2; exit 1; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }
[[ -f "${DRAFT_HOST}/config.json" ]] || {
  echo "Missing assistant config: ${DRAFT_HOST}/config.json" >&2
  echo "Run: make prepare" >&2
  exit 1
}
podman image exists "${IMAGE}" || podman pull "${IMAGE}"
mkdir -p "${DEST}"

extract() {
  local source="$1"
  local destination="$2"
  podman run --rm --entrypoint cat "${IMAGE}" "${source}" >"${destination}"
}

extract /opt/venv/lib/python3.12/site-packages/vllm/model_executor/models/registry.py \
  "${DEST}/registry.py"
extract /opt/venv/lib/python3.12/site-packages/vllm/model_executor/models/interfaces.py \
  "${DEST}/interfaces.py"
extract /opt/venv/lib/python3.12/site-packages/vllm/model_executor/models/qwen3_dflash.py \
  "${DEST}/qwen3_dflash.py"
extract /opt/venv/lib/python3.12/site-packages/vllm/v1/worker/gpu/spec_decode/dflash/utils.py \
  "${DEST}/dflash-utils.py"

python3 - "${DEST}" "${DRAFT_HOST}/config.json" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
assistant_config = Path(sys.argv[2])

def replace_once(path: Path, old: str, new: str) -> None:
    text = path.read_text()
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"Expected one compatibility anchor in {path}, found {count}")
    path.write_text(text.replace(old, new))

replace_once(
    root / "registry.py",
    '    "MuseGlimmerAssistantModel": ("qwen3_dflash", "DFlashQwen3ForCausalLM"),\n',
    '    "MuseGlimmerAssistantModel": ("qwen3_dflash", "DFlashQwen3ForCausalLM"),\n'
    '    "DFlashMuseGlimmerAssistantModel": ("qwen3_dflash", "DFlashQwen3ForCausalLM"),\n',
)
replace_once(
    root / "interfaces.py",
    '''        assert hasattr(parent_ref, "model"), (
            "Model instance must have 'model' attribute to set number of layers"
        )
        assert isinstance(parent_ref.model, EagleModelMixin), (
            "Model instance must inherit from EagleModelMixin to set auxiliary layers"
        )
        parent_ref.model._set_aux_hidden_state_layers(layers)
''',
    '''        holder = getattr(parent_ref, "model", parent_ref)
        assert isinstance(holder, EagleModelMixin), (
            "Model instance must inherit from EagleModelMixin to set auxiliary layers"
        )
        holder._set_aux_hidden_state_layers(layers)
''',
)
replace_once(
    root / "interfaces.py",
    '''        assert hasattr(parent_ref, "model"), (
            "Model instance must have 'model' attribute to get number of layers"
        )
        assert hasattr(parent_ref.model, "layers"), (
            "Model instance must have 'layers' attribute to get number of layers"
        )
        num_layers = len(parent_ref.model.layers)
''',
    '''        holder = getattr(parent_ref, "model", parent_ref)
        assert hasattr(holder, "layers"), (
            "Model instance must have 'layers' attribute to get number of layers"
        )
        num_layers = len(holder.layers)
''',
)
replace_once(
    root / "qwen3_dflash.py",
    '''        for name, loaded_weight in weights:
            if "midlayer." in name:
''',
    '''        for name, loaded_weight in weights:
            name = name.replace("encoder.output_norm_enc.", "hidden_norm.")
            name = name.replace("encoder.fc.", "fc.")
            if "midlayer." in name:
''',
)
replace_once(
    root / "dflash-utils.py",
    '    target_inner = target_language_model.model\n',
    '    target_inner = getattr(target_language_model, "model", target_language_model)\n',
)

config = json.loads(assistant_config.read_text())
config["vocab_size"] = 202048
config["use_sliding_window"] = True
(root / "assistant-config.json").write_text(json.dumps(config, indent=2) + "\n")
PY

python3 -m py_compile \
  "${DEST}/registry.py" \
  "${DEST}/interfaces.py" \
  "${DEST}/qwen3_dflash.py" \
  "${DEST}/dflash-utils.py"

echo "Generated b12x-compatible Muse overlays from pinned image."
