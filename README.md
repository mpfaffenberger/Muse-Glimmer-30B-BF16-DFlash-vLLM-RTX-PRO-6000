# Muse Glimmer 30B BF16 + DFlash on RTX PRO 6000

> A reproducible single-GPU deployment for Muse Glimmer 30B BF16 with DFlash
> speculative decoding, served through vLLM's OpenAI-compatible API.

[![Hardware](https://img.shields.io/badge/hardware-RTX_PRO_6000_Blackwell-76B900)](#hardware)
[![vLLM](https://img.shields.io/badge/vLLM-PR_%2351655-blue)](#runtime-provenance)
[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)

## What you get

- One NVIDIA RTX PRO 6000 Blackwell with 96 GB VRAM.
- Local Muse Glimmer 30B BF16 target weights.
- Optional Muse DFlash assistant with 16-token speculative blocks.
- Muse reasoning and automatic tool-call parsers.
- A CUDA 13.2 b12x image pinned by immutable digest.
- Minimal Muse compatibility overlays generated from the pinned image.
- Health, static validation, status, logs, and functional smoke commands.
- Backward-compatible endpoint `http://qwen36-27b:8000/v1` for containers on
  the existing `homelab-public` network.

This recipe keeps the legacy Qwen hostname and served-model alias by default so
existing clients do not need coordinated changes. DNS names are infrastructure,
not sworn testimony about which transformer lives inside the box.

## Status

The image contains native Muse target, assistant, reasoning, and tool-parser
support, but predates four DFlash compatibility fixes from vLLM PR #51655.
The bootstrap derives image-matched files from the pinned image and applies only
those fail-closed edits; it does not replace b12x modules with incompatible
upstream copies.

## Hardware

Validated target platform:

- NVIDIA RTX PRO 6000 Blackwell Max-Q Workstation Edition
- 96 GB VRAM
- NVIDIA CDI device `nvidia.com/gpu=all`
- Rootless Podman; Compose is optional
- Approximately 56 GB for BF16 target weights, plus draft and KV-cache memory

A lower-memory GPU requires quantized target weights and different memory
settings. YAML cannot negotiate with physics, despite its confidence.

## Prerequisites

Place the target and assistant under one model root:

```text
/var/home/bazzite/models/
├── Muse-Glimmer-30B/
└── Muse-Glimmer-30B-assistant/
```

The target directory must contain the model config, tokenizer, processor, chat
template, safetensor index, and all weight shards. The assistant directory is
required by the default DFlash configuration. Run `make prepare` to download
`meta-models/Muse-Glimmer-30B-assistant` with the Hugging Face CLI; gated access
may require `HF_TOKEN` and prior license acceptance.

The external Podman network must already exist:

```bash
podman network exists homelab-public || podman network create homelab-public
```

## Quick start

```bash
git clone https://github.com/mpfaffenberger/Muse-Glimmer-30B-BF16-DFlash-vLLM-RTX-PRO-6000.git
cd Muse-Glimmer-30B-BF16-DFlash-vLLM-RTX-PRO-6000
cp .env.example .env
$EDITOR .env

make validate
make prepare  # downloads the official DFlash assistant if it is missing
make pull
make bootstrap
make start
make logs
```

Startup may take several minutes while 56 GB of target weights load and CUDA
kernels warm up. The health check allows an eight-minute start period.

## Verify

```bash
make status
make smoke
```

`make smoke` validates all three useful layers:

1. `/health` responds.
2. `/v1/models` advertises the configured model alias.
3. A chat completion returns meaningful generated text containing `GLIMMER_OK`.

A green health route without usable generation is not a successful deployment;
it is merely an HTTP server with excellent self-esteem.

## API endpoints

From Boodleton or another container on `homelab-public`:

```text
http://qwen36-27b:8000/v1
```

From the host:

```text
http://127.0.0.1:8000/v1
```

From the LAN, when permitted by host firewall policy:

```text
http://HOST_LAN_IP:8000/v1
```

The default served model ID is also retained for compatibility:

```text
qwen3.6-27b
```

For honest naming, set this in `.env` and update clients together:

```dotenv
SERVED_MODEL_NAME=Muse-Glimmer-30B-BF16
```

## Configuration

Copy `.env.example` to `.env`. Important settings:

| Variable | Default | Purpose |
|---|---|---|
| `CONTAINER_NAME` | `qwen36-27b` | Internal Podman DNS hostname |
| `SERVED_MODEL_NAME` | `qwen3.6-27b` | OpenAI API model identifier |
| `MODELS_ROOT` | `/var/home/bazzite/models` | Host model directory |
| `MUSE_MODEL_PATH` | `/models/Muse-Glimmer-30B` | Target path in container |
| `MUSE_DRAFT_MODEL_PATH` | `/models/Muse-Glimmer-30B-assistant` | DFlash path in container |
| `MAX_MODEL_LEN` | `262144` | Maximum accepted context |
| `MAX_NUM_SEQS` | `8` | Scheduler concurrency ceiling |
| `GPU_MEMORY_UTILIZATION` | `0.94` | vLLM memory reservation target |
| `DFLASH_SPEC_TOKENS` | `16` | Proposed tokens per draft block |

The 262,144-token serving ceiling exceeds the checkpoint's declared 131,072
positions, so the runtime explicitly sets `VLLM_ALLOW_LONG_MAX_MODEL_LEN=1`.
This raises the accepted request limit; validate quality on your actual long
contexts rather than assuming positional extrapolation is free magic.

Do not casually increase the memory fraction while another CUDA workload is
resident. OOM is not a benchmark result.

## Compose compatibility

`compose.yaml` mirrors the primary launch configuration for hosts with a Compose
provider. The included Make targets deliberately use direct `podman run`, so
`podman-compose` is not required on the validated host.

## Operations

```bash
make bootstrap  # derive and patch overlays from the pinned image
make validate   # syntax, pins, optional Compose, and network validation
make prepare    # download meta-models/Muse-Glimmer-30B-assistant
make pull       # pull the pinned runtime image
make start      # preflight local model paths and launch
make logs       # follow vLLM logs
make status     # container health and GPU state
make smoke      # health + model listing + generation
make restart    # replace the deployment
make stop       # stop and remove the container
```

## Runtime provenance

### Container

```text
ghcr.io/liquidgravityai/vllm-muse-glimmer@sha256:e5d90749f576f0774c1b09a1e3f38b7eabad30721027576ce0bffd37a4de1a26
```

The image reports CUDA 13.2, Torch 2.12 `cu132`, Transformers 5.15, NCCL
2.30.4, and a Blackwell b12x vLLM stack. It is pinned by digest rather than a
mutable tag.

### Muse compatibility overlays

The fixes are derived from vLLM PR
[#51655](https://github.com/vllm-project/vllm/pull/51655), but raw PR files are
not mounted because their upstream base is incompatible with this custom b12x
image. `scripts/bootstrap-overlays.sh` instead extracts the exact image files
and applies assertion-guarded edits for:

- the rewritten `DFlashMuseGlimmerAssistantModel` registry alias;
- multimodal Eagle auxiliary-layer unwrapping;
- official assistant `encoder.fc` and norm weight-name mapping;
- multimodal DFlash target sharing; and
- assistant vocabulary/sliding-window defaults in a runtime-only config.

Generated files live under ignored `.runtime/overlays/`. Every replacement
must match exactly once, so an image update fails closed until the compatibility
edits are reviewed again.

## Why not host networking?

The reference deployment used host networking and bound vLLM to loopback. That
works for host-local callers but does not create Podman DNS for
`qwen36-27b`. This recipe instead joins `homelab-public` and listens inside the
container on `0.0.0.0:8000`, preserving the established Boodleton URL.

The port is also published to the host. Do not expose it directly to the public
internet without authentication, TLS, request limits, and appropriate model
safety controls.

## Troubleshooting

### `Name or service not known`

Confirm both services share the external network:

```bash
podman inspect qwen36-27b boodleton \
  --format '{{.Name}} {{json .NetworkSettings.Networks}}'
podman exec boodleton getent hosts qwen36-27b
```

### Missing assistant model

`make start` fails before launch if either model directory is absent. Set
`MUSE_DRAFT_MODEL_PATH` to the actual local assistant path; do not point it at
the target model and hope DFlash appreciates the gesture.

### Server healthy but responses are empty or junk

Run `make smoke` and inspect `make logs`. Confirm the generated overlays are mounted
and the logs resolve a native Muse architecture/parser path. The generic
`TransformersMultiModalForCausalLM` fallback was observed to load weights but
produce unusable output, so it is explicitly not considered supported here.

### FlashInfer JIT cannot find `nvcc`

This image carries the qualified CUDA toolchain. Sampling is conservatively set
with `VLLM_USE_FLASHINFER_SAMPLER=0`; attention still uses FlashInfer. Remove
that override only after validating the image's sampler path on your host.

## Security

The endpoint has no API authentication or TLS. Keep it on a trusted private
network or place an authenticated reverse proxy in front. Mounts are read-only,
SELinux relabeling is disabled only for those explicit host paths, and the
container receives the NVIDIA CDI GPU device but not the Podman socket.

## Credits and license

See [CREDITS.md](CREDITS.md) for model, runtime, patch, and structural
provenance. Repository-authored scripts and documentation are MITNC-1.0 licensed.
Upstream components retain their respective licenses.
