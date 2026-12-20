# Credits and provenance

- Muse Glimmer model artifacts are distributed by Meta under their accompanying license and usage policy.
- The serving runtime is built by [Liquid Gravity AI](https://github.com/liquidgravityai) from the local-inference-lab b12x stack.
- Muse Glimmer compatibility behavior is derived from [vLLM PR #51655](https://github.com/vllm-project/vllm/pull/51655), authored from `xianbaoqian/vllm`; image-matched overlays are generated from the immutable runtime image rather than copying incompatible upstream files.
- Repository structure and operational discipline were inspired by [MiniMax-M3-NVFP4-DSpark-vLLM-4x-DGX-Spark](https://github.com/mpfaffenberger/MiniMax-M3-NVFP4-DSpark-vLLM-4x-DGX-Spark).

This repository's scripts and documentation are MITNC-1.0 licensed. The model, container layers, vLLM sources, CUDA components, and other dependencies retain their upstream licenses.
