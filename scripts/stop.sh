#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi
podman rm --force --time 120 "${CONTAINER_NAME:-qwen36-27b}" 2>/dev/null || true
