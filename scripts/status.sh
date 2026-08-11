#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi
container="${CONTAINER_NAME:-qwen36-27b}"
podman ps --all --filter "name=^${container}$" \
  --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
echo
if podman inspect "${container}" >/dev/null 2>&1; then
  podman inspect "${container}" --format 'health={{if .State.Health}}{{.State.Health.Status}}{{else}}not-configured{{end}}'
fi
nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu,power.draw \
  --format=csv,noheader
