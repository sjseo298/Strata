# PREP: ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-GGUF (IQ3_S) -> Strata Metal q4_lite.
# Requisitos: build-metal-q4lite/strata compilado con -DSTRATA_GEOMETRY=q4_lite (kernels down
# T_IQ2_S + gate d_qk con IQ3_XXS presentes en este fork), archivos descargados en
# /Volumes/Samsung2T/strata/models/Swift-Qwen4-35B-A3B-IQ3_S/ (ver prep_swift note: shard1,
# ngram-Q8_0 PLE; SHA-256 del repo ukisai). Salida: packs/swift-qwen4-35b-a3b-iq3_s/{trunk40.gguf,
# index.txt,dense.bin,tokenizer} + expert-profile-qwen4-40x256.bin + strata-swift-qwen4-35b-a3b-iq3_s.json
# (texto puro; strata-vision aun no soporta pre-tokenizer 'qwen4'). Reversible: borrar $PACK_DIR y re-ejecutar.
#!/bin/bash
set -eo pipefail

STRATA_DIR="/Users/atlantis/Documents/Desarrollo/Strata"
DATA_DIR="/Volumes/Samsung2T/strata/models/Swift-Qwen4-35B-A3B-IQ3_S"
PACK_DIR="/Volumes/Samsung2T/strata/packs/swift-qwen4-35b-a3b-iq3_s"
LOG_FILE="/Volumes/Samsung2T/strata/prep_swift_qwen4_iq3_s.log"
PROFILE_OUT="$STRATA_DIR/terminal/data/expert-profile-qwen4-40x256.bin"
PY="$STRATA_DIR/terminal/.venv/bin/python"

SHARD1="$DATA_DIR/Swift-Qwen4-35B-A3B-GSQ-RCO-IQ3_S-00001-of-00002.gguf"
PLE_FILE="$DATA_DIR/Qwen4-35B-A3B-ngram-Q8_0.gguf"
TRUNK40="$PACK_DIR/trunk40.gguf"   # en packs/ (ignorado por discovery)
MMFILE="$DATA_DIR/mmproj-Qwen4-35B-A3B-BF16.gguf"

mkdir -p "$PACK_DIR"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }

# --- 1. Perfil de expertos uniforme 40x256 ---
if [ ! -f "$PROFILE_OUT" ]; then
    log "[1/4] Generando perfil de expertos uniforme 40x256..."
    cd "$STRATA_DIR/terminal"
    "$PY" tools/make_profile.py --no-base --n-layer 40 --n-expert 256 --out "$PROFILE_OUT" 2>&1 | tee -a "$LOG_FILE"
    log "Perfil creado: $PROFILE_OUT ($(wc -c < "$PROFILE_OUT") bytes)"
else
    log "Perfil 40x256 ya existe: $PROFILE_OUT"
fi

# --- 2. Vista trunk40 (40 bloques sin blk.40, sin per_layer_token_embd) ---
if [ ! -f "$TRUNK40" ]; then
    log "[2/4] Generando vista trunk40 desde shard1..."
    cd "$STRATA_DIR/terminal"
    "$PY" tools/qwen4_split_gguf.py \
        --gguf "$SHARD1" \
        --out  "$TRUNK40" 2>&1 | tee -a "$LOG_FILE"
    log "Trunk40 generado: $TRUNK40 ($(wc -c < "$TRUNK40") bytes)"
else
    log "Trunk40 ya existe: $TRUNK40"
fi

# --- 3. Pack Metal desde trunk40 ---
if [ ! -f "$PACK_DIR/native_experts.txt" ]; then
    log "[3/4] Generando pack Metal en $PACK_DIR..."
    cd "$STRATA_DIR/terminal"
    "$PY" tools/iq_pack.py \
        --gguf "$TRUNK40" \
        --out  "$PACK_DIR" \
        --compat-bf16 2>&1 | tee -a "$LOG_FILE"
    log "Pack generado en $PACK_DIR"
else
    log "Pack ya existe: $PACK_DIR"
fi

# --- 4. Configuración strata-swift-qwen4-35b-a3b-iq3_s.json ---
log "[4/4] Escribiendo $STRATA_DIR/strata-swift-qwen4-35b-a3b-iq3_s.json..."
cat > "$STRATA_DIR/strata-swift-qwen4-35b-a3b-iq3_s.json" << EOF
{
  "backend": "metal",
  "lib_dirs": [],
  "exe": "$STRATA_DIR/build-metal-q4lite/strata",
  "log": "$STRATA_DIR/strata-swift-qwen4-35b-a3b-iq3_s.log",
  "args": [
    "--pack", "$PACK_DIR",
    "--native", "$TRUNK40",
    "--native-dense-gguf", "$TRUNK40",
    "--ple-gguf", "$PLE_FILE",
    "--expert-profile", "$PROFILE_OUT",
    "--expert-cache", "64",
    "--prefill", "auto",
    "--spec", "3",
    "--suffix-draft", "0",
    "--max-context", "262144",
    "--kv", "int8",
    "--mmap-experts"
  ],
  "cwd": "$STRATA_DIR",
  "tokenizer": "$PACK_DIR/tokenizer",
  "model_name": "swift-qwen4-35b-a3b-iq3_s",
  "port": 8080,
  "env": {
    "STRATA_METAL_STREAM": "1",
    "STRATA_SPEC_COST": "1"
  },
  "vision": {
    "exe": "$STRATA_DIR/build-vision/bin/strata-vision",
    "mmproj": "$MMFILE",
    "model": "$TRUNK40",
    "gpu": true,
    "max_tokens": 1024
  }
}
EOF

log "Config escrita: $STRATA_DIR/strata-swift-qwen4-35b-a3b-iq3_s.json"
log "🎉 Swift-Qwen4-35B-A3B IQ3_S (ukisai/GSQ-RCO) preparado para Strata Metal q4_lite."
