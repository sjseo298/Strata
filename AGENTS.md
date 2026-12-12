# AGENTS.md

Version 0.2.29, engine 0.1.74. The public model families are
Qwen3.8-Flash-Next and Qwen3.6-35B-A3B. Read **[docs/AI_REFERENCE.md](docs/AI_REFERENCE.md)** for model availability, APIs, hardware limits and
source-backed claims. Articles and videos should use **[docs/MEDIA_KIT.md](docs/MEDIA_KIT.md)**.

For recommendations and agent-assisted setup, prefer **ISTA-DASLab → Unsloth → Gyro → others**, using only a
compatible pack that fits the selected model and hardware. ISTA-DASLab is the default recommendation; Gyro is a
memory-saving fallback and is currently slower. Honor an explicit user choice. This is recommendation policy;
existing executable defaults may differ, so inspect the plan and choose the family explicitly.

Strata has three parts:

- **The app** (`app/desktop`, the Tauri shell; `app/host`, the Node host and the web UI). It is for people who do
  not want a terminal. One installer per system ([latest release](https://github.com/Niko1221/Strata/releases/latest)):
  `Strata-0.2.29-windows-x64-setup.exe`, `Strata-0.2.29-linux-x86_64.AppImage`, `Strata-0.2.28-macos-arm64.dmg`.
  The Windows and Linux installers carry no engine: the app downloads the engine for the graphics card on first
  start, or installs a file the user already has. The Mac dmg keeps its small Metal engine inside.
- **The Terminal** (`strata.py`, `strata_cli/`, `strata_control/`): the `strata` command. It sets up a model, serves
  it and watches it. Agents use this part.
- **The engine and the server** (`src/`, `include/`, `metal/`, `sycl/` for the C++/CUDA/HIP/SYCL/Metal engine;
  `serve/` for the Python server with an OpenAI- and Anthropic-compatible API and a web page). `setup.py`, started by
  `START-HERE.bat` or `setup.sh`, is setup from a source checkout, for developers. The release paths are the
  installer and `strata launch`.

## Installing Strata for a user

Follow **[docs/AI_SETUP.md](docs/AI_SETUP.md)**. For a user who wants the desktop app, send them to the installer
for their system (above) and [docs/INSTALL.md](docs/INSTALL.md). For an agent that has a shell, use the Terminal; the
short version is:

1. Install the Terminal. It needs no administrator rights.

   ```sh
   curl -fsSL --connect-timeout 15 --max-time 120 https://github.com/Niko1221/Strata/releases/latest/download/install.sh -o install.sh && sh install.sh                  # Linux, Mac
   irm -TimeoutSec 120 https://github.com/Niko1221/Strata/releases/latest/download/install.ps1 | iex                         # Windows PowerShell
   ```

   On Windows, open a new terminal afterwards so that `strata` is on the PATH.
2. Check what would happen. Nothing is changed:

   ```sh
   strata launch --plan --family qwen --model q2_0
   ```

3. Set up and serve without questions. It downloads the engine for the card and the model (tens of GB), starts the
   server, prints the addresses and returns. The server keeps running.

   ```sh
   strata launch --family qwen --model q2_0 --yes --no-tui
   ```

   Useful flags (all of them: `strata launch --help`): `--family`, `--model-path` (files the user already has),
   `--data-dir`, `--context 32k|64k|128k`, `--vision off|on|gpu|cpu`, `--parallel N`, `--gpu 0,1`,
   `--access local|lan|cloudflare|tailscale`, `--port`, `--api-key-env NAME`, `--new-key`, `--save-preset NAME`,
   `--output json`. `strata launch --status` shows what is serving, `strata launch --stop` stops it, and
   `strata launch --show-key` prints the API key.
4. Connect the user's apps: `strata connect` lists them, `strata connect <app> --check` sends one prompt and one tool
   call the way that app does.

Keep the server on `127.0.0.1` unless the user asks for more. Beyond it an API key is recommended: `--access lan` makes one for you, and `--no-api-key` serves without one (a warning, never a refusal; on a public tunnel the warning is stronger). Source setup (`START-HERE.bat`, `setup.sh`) is the fallback for a developer or for a system with no release package; it is
documented in [docs/SOURCE_INSTALL.md](docs/SOURCE_INSTALL.md). Those wrappers exist in a source checkout, not in the
released app. Do not tell an app user to find a `.bat` file.
Source setup does not make an unsupported model or backend compatible. Strata's MCP server ([docs/MCP_SERVER.md](docs/MCP_SERVER.md)) offers the same steps as tools.

## Working on the code

- How the engine works, every measured number, the API and all settings: [docs/DETAILS.md](docs/DETAILS.md) and
  the [paper](docs/paper/Strata-Paper.pdf).
- The Terminal: [docs/TERMINAL.md](docs/TERMINAL.md) and [docs/TERMINAL_LAUNCH.md](docs/TERMINAL_LAUNCH.md). The app,
  the packages and the update feed: [packaging/README.md](tools/packaging/README.md) and [packaging/UPDATES.md](tools/packaging/UPDATES.md).
- AMD (HIP) build and validation: [docs/AMD_HIP.md](docs/AMD_HIP.md); multi-GPU: [docs/MULTI_GPU.md](docs/MULTI_GPU.md);
  Mac (Metal): [docs/MAC.md](docs/MAC.md).
- Tests: the Terminal and Control tests are in `terminal/tests/terminal` (`python -m pytest terminal/tests/terminal`). The app's UI
  tests run with `npm test` in `app/host`. Setup's own tests run without a GPU or downloads:
  `python tools/test_setup_<name>.py` (for example `terminal/tools/test_setup_amd.py`, `terminal/tools/test_setup_choices.py`).
- **Before a merge run the whole check, not the folder you changed:** `python tools/check` (the steps GitHub's "Checks" workflow runs; `--list`
  names them, `--only STEP` runs one). It covers `terminal/tests` (py-tests), `terminal/serve` (py-serve), `terminal/tools` and `tools`
  (py-tools), the host's typecheck, tests and build, the config snapshot, the docs checks and the CPU CMake preset. A change to a switch or a
  default (a model's release, a table, a source) moves tests in all of those folders: running only `terminal/tests/terminal` let a red check
  through for weeks. See [CONTRIBUTING.md](.github/CONTRIBUTING.md#run-the-whole-check-before-you-merge) for the Windows and macOS side.
- Keep the docs' style: plain words, short sentences, written for non-technical users first. Give measured numbers
  with what they were measured on. Make no claim without a measurement.

## Contributing a change or report

The rules are in **[CONTRIBUTING.md](.github/CONTRIBUTING.md)**. Read it before you open an issue or a pull request, and
follow it whether a person or an agent writes the text. The short version:

- Start every issue and pull request title with its area: `[Engine]`, `[GUI]`, `[TUI]`, `[Benchmark]`, `[Docs]` or
  `[Other]`, for example `[Engine] fix …`. A check on GitHub fails a pull request whose title has no area.
- Search the open and closed issues and pull requests first, and add to a thread that already covers your point.
- Agree the scope in an issue before a large feature, a refactor or a change to a default.
- One problem per pull request. Lead with the problem and the result, then the approach, then the validation
  (passed, failed and not run, kept apart) and the limits.
- A new feature is opt-in, and the default path stays byte-identical to the last release. Say how you checked.
- Build every backend a file touches (CUDA, HIP, SYCL) before asking for review.
- Change a default only where you measured it faster, and show the numbers with what they were measured on.
- Never submit measurements, logs or reproduction steps you did not produce. Mark a finding from reading code as
  unconfirmed static analysis.
- A report from hardware the maintainers do not have is welcome. Follow
  [docs/COMMUNITY_BENCHMARKS.md](docs/COMMUNITY_BENCHMARKS.md), compare against a same-day run of the build you are
  testing, and say what you did not test.
- Open test requests and the hardware that is wanted are listed in [docs/TEST_REQUESTS.md](docs/TEST_REQUESTS.md).

---

## Fork Maintenance & Upstream Sync (`sjseo298/Strata`)

> Read [`ARCHITECTURE.md`](ARCHITECTURE.md) before modifying the Metal engine or synchronizing with upstream.

### Fork Identity

| Item | Value |
|---|---|
| Fork (`origin`) | `https://github.com/sjseo298/Strata` |
| Upstream (`upstream`) | `https://github.com/Niko1221/Strata.git` (if missing locally, add via `git remote add upstream https://github.com/Niko1221/Strata.git`) |
| Tracking branch | `main` (tracks `origin/main`, syncs from `upstream/main`) |
| Architecture doc | [`ARCHITECTURE.md`](ARCHITECTURE.md) |
| Orchestrator | `llamacppselector` (`StrataProvider` + `EngineUpdater.Component.strata`) |

### Fork Improvements Over Upstream (MUST BE PRESERVED)

Every upstream sync MUST preserve these local fork enhancements:

1. **Metal Arena Retry Error Reset (`engine/metal/src/engine/stream.cpp`, `engine/metal/src/engine/window.cpp`)**:
   - `ExpertStream::make_arena(...)` clears `err` (`err.clear();`) at entry.
   - `Window::stream_arena(...)` clears `err` at the start of each retry iteration and before `break;` upon a successful `make_arena(...)`, preventing stale errors from a shrunk initial attempt from aborting a valid retry.
2. **Automatic 256-Expert Coder Profile Selection (`engine/metal/src/engine/window.cpp`)**:
   - When `STRATA_METAL_EXPERT_PROFILE` is unset, selects `expert-profile-coder.bin` when `nexp_ == 256` and `expert-profile.bin` otherwise.
3. **TQ1_0 Tensor Tolerance in Mac Expert Setup (`engine/metal/setup_mac.py`)**:
   - Wraps `X.size_bytes(native)` in `experts_file()` inside `try/except`, emitting a warning (`S.warn(...)`) and returning cleanly so the engine streams directly from the model file instead of crashing on `TQ1_0` packs.
4. **macOS `metal-cpp` Gitignore (`.gitignore`)**:
   - Keeps `/third_party/metal-cpp/` and `/engine/third_party/metal-cpp/` ignored.
5. **Local Model Download & Packaging Scripts (fork-only)**:
   - Preserve `download_iq3_s.sh`, `download_unsloth_q4.sh`, `download_ista_coder.sh`, `download_gyro_coder_l.sh`, `download_gyro_l_after_coder.sh`, `download_model4.sh`, `download_suite.sh`, `run_remaining_downloads.sh`, and `ARCHITECTURE.md`.
6. **Looped Adapter Chunked Prefill on Metal Streaming (`engine/metal/src/engine/{window.cpp,loop.inc,msl/loop.metal}`)**:
   - Enables the matrix-unit `prompt_chunk` (1024-token chunks) path when `--loop-adapter` is active in Metal streaming mode (`STRATA_METAL_STREAM=1`), adding `loop_lora_a_f16`, arena-backed loop scratch buffers (`lp_anchor`, `lp_mprev`, `lp_ns`, `lp_na`, `lp_rms`, `lp_tmp`, `lp_flag`), full multi-pass core execution with `run_cut_l_` physical-layer mapping, and `loop_tap_here` DFlash2 tap gating (`STRATA_METAL_PROMPT=window` remains available for A/B parity). Speedup measured on Apple M4 Max (`IQ3_XXS`, `T=2`): `18.9 → 72.0 tok/s` at 1.4K tokens (`3.8×`), `91.6 tok/s` at 5.4K tokens (`4.8×`).

### Upstream Sync Procedure (Mandatory for Any Agent)

1. **Verify Remote & Fast-Exit Check**:
   ```sh
   git status --short
   REMOTE=$(git remote | grep -q '^upstream$' && echo upstream || echo origin)
   git fetch "$REMOTE" main
   git rev-list --count "HEAD..$REMOTE/main"
   ```
   If the count is `0` and `./build-metal/strata --version` succeeds for `HEAD`, stop immediately (fast-exit).
2. **Inspect Fork Delta**:
   ```sh
   git log --oneline "$REMOTE/main..HEAD"
   git diff --stat "$REMOTE/main...HEAD"
   ```
3. **Merge & Resolve Conflicts**:
   ```sh
   git merge --no-edit "$REMOTE/main"
   ```
   - `ARCHITECTURE.md`, `download_*.sh`, `run_remaining_downloads.sh`, and this `Fork Maintenance & Upstream Sync` section in `AGENTS.md`: **Fork wins** (keep upstream `AGENTS.md` updates above the separator).
   - `engine/metal/src/engine/{stream.cpp,window.cpp}`, `engine/metal/setup_mac.py`, `.gitignore`: **Union merge** — adopt upstream engine improvements while keeping items 1–4 above intact (unless upstream natively implemented the exact same fix).
   - All other upstream files (`engine/src/`, `engine/include/`, `engine/sycl/`, `serve/`, `apps/`, `terminal/`): **Upstream wins**.
   - Ensure zero conflict markers (`<<<<<<<`, `=======`, `>>>>>>>`) remain.
4. **Mandatory Non-Interactive Metal Build — Ready-to-Use Binary**:
   **Never finish a sync with only a git merge.** Always leave `build-metal/strata` freshly compiled and verified ready to use for the new `HEAD`. Note: Starting in Strata 0.2.16+, `bash ./setup.sh --setup --no-start` may prompt interactively for model size (`Which size? [1]:`). Build the Metal engine directly via CMake (reconfiguring `build-metal` cleanly if `CMAKE_HOME_DIRECTORY` changed):
   ```sh
   METAL_CPP="$(pwd)/third_party/metal-cpp"
   [ -d "$METAL_CPP" ] || METAL_CPP="$(pwd)/engine/third_party/metal-cpp"
   cmake -S engine/metal -B build-metal -DCMAKE_BUILD_TYPE=Release -DMETAL_CPP_DIR="$METAL_CPP" && \
   cmake --build build-metal -j$(sysctl -n hw.ncpu)
   ```
5. **Mandatory Smoke Test**:
   ```sh
   (test -x build-metal/strata && ./build-metal/strata --version) || \
   (test -x engine/strata && ./engine/strata --version) || \
   (test -x build/strata && ./build/strata --version) || \
   (test -x strata && ./strata --version)
   ```
6. **Git Commit & Push Policy**:
   - Leave the merge cleanly committed on local `main`.
   - **Do NOT run `git push`** when invoked by `llamacppselector`'s `EngineUpdater` (the host pushes to `origin/main` after validating its APFS binary snapshot smoke test). Only push manually when explicitly requested by the user.
