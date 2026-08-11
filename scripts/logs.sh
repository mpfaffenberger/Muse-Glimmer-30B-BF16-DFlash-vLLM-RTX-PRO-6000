#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi
exec podman logs --follow --tail 200 "${CONTAINER_NAME:-qwen36-27b}"
