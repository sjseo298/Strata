# Architecture — `Strata` (Fork `sjseo298/Strata`)

> Technical architecture reference for `Strata` as used and maintained in the `llamacppselector` Apple Silicon ecosystem.
> Upstream repository: [`Niko1221/Strata`](https://github.com/Niko1221/Strata). Fork repository: [`sjseo298/Strata`](https://github.com/sjseo298/Strata).
> For deep engine details and benchmarks, see [`docs/DETAILS.md`](docs/DETAILS.md), [`docs/MAC.md`](docs/MAC.md), and [`docs/AI_REFERENCE.md`](docs/AI_REFERENCE.md).

---

## 1. System Overview

Strata is a multi-backend local LLM inference platform optimized for large MoE models (e.g., `DeepSeekV4.1-Flash`, `Qwen3.8-Flash-Next`, `Qwen3.6-35B-A3B`) with **expert streaming** from disk/host RAM into GPU arenas so models larger than VRAM/Metal working set run smoothly.

```
┌──────────────────────────────────────────────────────────────────────┐
│  User Surfaces                                                       │
│    apps/desktop (Tauri GUI) + apps/host (Node host + Web UI)         │
│    strata.py · strata_cli/ · strata_control/ (Terminal CLI & TUI)    │
├──────────────────────────────────────────────────────────────────────┤
│  HTTP / API Server (serve/)                                          │
│    Python OpenAI- & Anthropic-compatible server + /slots telemetry   │
│    Multi-slot routing (--parallel N) · web chat UI                   │
├──────────────────────────────────────────────────────────────────────┤
│  Native Inference Engines                                            │
│    metal/  (Apple Silicon Metal C++ engine → build-metal/strata)     │
│    src/, include/  (CUDA / HIP / core C++ engine)                    │
│    sycl/  (Intel SYCL backend)                                       │
└──────────────────────────────────────────────────────────────────────┘
```

---

## 2. Directory Map

| Path | Responsibility |
|---|---|
| `engine/metal/` | Apple Silicon Metal C++ inference engine (`engine/metal/src/engine/{stream.cpp,window.cpp,...}`), Metal setup (`engine/metal/setup_mac.py`), expert streaming tools (`engine/metal/tools/stream_experts.py`), and `third_party/metal-cpp/` (fetched on Mac, gitignored). |
| `engine/src/`, `engine/include/` | Core C++ engine for CUDA/HIP backends and shared headers. |
| `engine/sycl/` | SYCL backend for Intel GPUs. |
| `serve/` | Python HTTP server (`serve.server`) exposing OpenAI- and Anthropic-compatible endpoints plus `/slots` live telemetry consumed by `llamacppselector`'s `StrataProvider`. |
| `terminal/` | Terminal CLI (`strata launch`, `strata connect`, `terminal/setup.py`, status/stop/presets). |
| `apps/desktop/`, `apps/host/` | Tauri desktop shell and Node host/web UI. |
| `data/` | Expert activation profiles (e.g. `expert-profile.bin`, `expert-profile-coder.bin`) used to rank expert residency in the Metal streaming arena. |
| `setup.sh`, `setup.py` | Developer source-checkout setup and build orchestrator (`bash ./setup.sh --setup --no-start`). |
| `build-metal/strata` | Compiled Metal binary on Apple Silicon (verified via `--version`). |
| `download_*.sh`, `run_remaining_downloads.sh` | Fork-only model download and packaging scripts for ISTA-DASLab, Unsloth, and Gyro model suites (262,144 context). |

---

## 3. Integration with `llamacppselector`

`llamacppselector` (`StrataProvider` + `EngineUpdater.Component.strata`):
- Invokes `build-metal/strata` / `serve.server` on backend port `29995` (default `LLM_PROXY_STRATA_BACKEND_PORT`).
- Supports multi-slot execution (`--parallel N`) with live slot telemetry via `/slots`.
- Builds from source via `bash ./setup.sh --setup --no-start` and verifies `--version` on `build-metal/strata` (falling back to `engine/strata`, `build/strata`, or `strata`).

---

## 4. Fork Extensions (Local — Must Be Preserved)

The following improvements live on top of upstream Strata (`sjseo298/Strata`):

1. **Metal arena retry error reset (`engine/metal/src/engine/stream.cpp`, `engine/metal/src/engine/window.cpp`)**:
   - Clears `err` at the start of `ExpertStream::make_arena(...)` and on each retry / successful break in `Window::stream_arena(...)`, preventing stale error strings from a shrunk initial attempt from poisoning a successful retry.
2. **Automatic 256-expert coder profile selection (`engine/metal/src/engine/window.cpp`)**:
   - When `STRATA_METAL_EXPERT_PROFILE` is unset, automatically selects `expert-profile-coder.bin` when `nexp_ == 256` (falling back to `expert-profile.bin` otherwise).
3. **TQ1_0 tensor tolerance in Mac expert streaming setup (`engine/metal/setup_mac.py`)**:
   - Wraps `X.size_bytes(native)` in `experts_file()` with `try/except`, emitting a warning and falling back to direct streaming from the model file instead of crashing when a pack uses unsupported tensor formats (e.g., `TQ1_0`).
4. **Mac `metal-cpp` gitignore (`.gitignore`)**:
   - Ignores `/third_party/metal-cpp/` and `/engine/third_party/metal-cpp/` downloaded during macOS builds so the working tree stays clean.
5. **Local model download & packaging suite (fork-only scripts)**:
   - `download_iq3_s.sh`, `download_unsloth_q4.sh`, `download_ista_coder.sh`, `download_gyro_coder_l.sh`, `download_gyro_l_after_coder.sh`, `download_model4.sh`, `download_suite.sh`, `run_remaining_downloads.sh` (resilient HTTP/1.1 downloads and 262k-context packaging).
6. **Looped adapter chunked prefill on Metal streaming (`engine/metal/src/engine/{window.cpp,loop.inc,msl/loop.metal}`)**:
   - Routes `--loop-adapter` prompts through the 1024-token matrix-unit `prompt_chunk` path when streaming on Apple Silicon (`3.8×–4.8×` faster prefill: `72–91.6 tok/s` vs `18.9 tok/s` on M4 Max `IQ3_XXS` `T=2`, with `STRATA_METAL_PROMPT=window` retained for A/B parity).
