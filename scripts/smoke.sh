#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi
base_url="${BASE_URL:-http://127.0.0.1:${HOST_PORT:-8000}/v1}"
model="${SERVED_MODEL_NAME:-qwen3.6-27b}"

curl --fail --silent --show-error "${base_url%/v1}/health" >/dev/null
models="$(curl --fail --silent --show-error "${base_url}/models")"
jq -e --arg model "${model}" '.data[] | select(.id == $model)' <<<"${models}" >/dev/null

response="$(curl --fail --silent --show-error --max-time 180 \
  "${base_url}/chat/completions" \
  -H 'Content-Type: application/json' \
  -d "$(jq -nc --arg model "${model}" '{
    model: $model,
    messages: [
      {role: "system", content: "You are concise. Reasoning strength: low."},
      {role: "user", content: "Reply with exactly GLIMMER_OK."}
    ],
    temperature: 0,
    max_tokens: 256
  }')")"
content="$(jq -r '.choices[0].message.content // empty' <<<"${response}")"
[[ "${content}" == *GLIMMER_OK* ]] || {
  jq . <<<"${response}" >&2
  echo "Smoke response did not contain GLIMMER_OK" >&2
  exit 1
}
echo "Smoke passed: ${content}"
