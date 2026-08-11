#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi
podman pull "${MUSE_VLLM_IMAGE:-ghcr.io/liquidgravityai/vllm-muse-glimmer@sha256:e5d90749f576f0774c1b09a1e3f38b7eabad30721027576ce0bffd37a4de1a26}"
