#!/bin/bash
# Video-only adaptation of huchukato/ComfyUI-Garage/vastai/mmh3-qwen21-provisioning.sh
# Original author: huchukato. No image generation checkpoints or storyboard image models.
# Vast.ai: keep the original container template and set PROVISIONING_SCRIPT to this file.
# H3_DRY_RUN=1 prints the plan without installing or downloading anything.
set -euo pipefail

COMFYUI_DIR="${COMFYUI_DIR:-${WORKSPACE:-/workspace}/ComfyUI}"
H3_PYTHON="${H3_PYTHON:-/venv/main/bin/python}"
H3_DRY_RUN="${H3_DRY_RUN:-0}"
H3_SINGULARITY="${H3_SINGULARITY:-1}"
# PRISM is the default generation model; stock FL2VA is optional.
H3_FL2VA="${H3_FL2VA:-0}"
H3_R2V="${H3_R2V:-1}"
H3_REF_TOOLS="${H3_REF_TOOLS:-$H3_R2V}"
H3_RELAYVSR="${H3_RELAYVSR:-1}"
# Distilled checkpoints may already contain the acceleration. Turbo LoRAs are opt-in.
H3_TURBO="${H3_TURBO:-0}"
H3_DIRECTOR="${H3_DIRECTOR:-1}"
H3_STRICT_RELAYVSR="${H3_STRICT_RELAYVSR:-0}"
AUTO_UPDATE="${AUTO_UPDATE:-false}"
# Optional tested Git commit or tag. No known-good ForgePack commit is assumed.
FORGEPACK_REF="${FORGEPACK_REF:-}"
H3_ATTEMPTS="${H3_ATTEMPTS:-4}"
export HF_HUB_DISABLE_IMPLICIT_TOKEN=1
export HF_HUB_DOWNLOAD_TIMEOUT="${HF_HUB_DOWNLOAD_TIMEOUT:-120}"
export HF_HUB_ETAG_TIMEOUT="${HF_HUB_ETAG_TIMEOUT:-30}"
export H3_ATTEMPTS COMFYUI_DIR
for name in H3_DRY_RUN H3_SINGULARITY H3_FL2VA H3_R2V H3_REF_TOOLS H3_RELAYVSR H3_TURBO H3_DIRECTOR H3_STRICT_RELAYVSR; do
    [[ "${!name}" =~ ^[01]$ ]] || { echo "$name must be 0 or 1" >&2; exit 1; }
done
[[ "$H3_ATTEMPTS" =~ ^[1-9]$|^10$ ]] || { echo "H3_ATTEMPTS must be 1..10" >&2; exit 1; }

NODES=(
    "https://github.com/ltdrdata/ComfyUI-Manager"
    "https://github.com/huchukato/ComfyUI-TagForge"
    "https://github.com/huchukato/ComfyUI-QwenVL-Mod"
    "https://github.com/huchukato/ComfyUI-ForgePack"
    "https://github.com/Koishi-Star/Euler-Smea-Dyn-Sampler"
    "https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite"
    "https://github.com/MoonGoblinDev/Civicomfy"
    "https://github.com/pixaroma/ComfyUI-Pixaroma"
    "https://github.com/huchukato/ComfyUI-PerfectVideoResolution"
    "https://github.com/huchukato/ComfyUI-GalleryPro"
    "https://github.com/huchukato/ComfyUI-MiniMaxH3-Director-Enhanced"
)
WORKFLOWS=(
    "https://github.com/huchukato/ComfyUI-Garage/raw/master/workflows/minimax/MiniMaxH3-I2VA-Qwen3.5-Forge.json"
    "https://github.com/huchukato/ComfyUI-Garage/raw/master/workflows/minimax/MiniMaxH3-FL2VA-Qwen3.5-Forge.json"
    "https://github.com/huchukato/ComfyUI-Garage/raw/master/workflows/minimax/MiniMaxH3-T2VA-Qwen3.5-Forge.json"
    "https://github.com/huchukato/ComfyUI-Garage/raw/master/workflows/minimax/MiniMaxH3-Singularity-R2VA-Qwen3.5-Forge.json"
    "https://github.com/huchukato/ComfyUI-Garage/raw/master/workflows/minimax/MiniMaxH3-Director-Legacy-Qwen3.5-Forge.json"
    "https://github.com/huchukato/ComfyUI-Garage/raw/master/workflows/minimax/MiniMaxH3-Director-NG-R2VA-Qwen3.5-Forge.json"
)
LARGE_MODELS=(
    "vae|minimax_h3_video_vae_fp16.safetensors|https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/vae/minimax_h3_video_vae_fp16.safetensors|5200000000"
    "vae|minimax_h3_audio_vae_fp32.safetensors|https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/vae/minimax_h3_audio_vae_fp32.safetensors|600000000"
    "text_encoders|qwen3vl_32b_heretic_minimax_h3_nvfp4.safetensors|https://huggingface.co/Momoking/Qwen3-VL-32B-Heretic-MiniMax-H3-NVFP4/resolve/main/qwen3vl_32b_heretic_minimax_h3_nvfp4.safetensors|15000000000"
    "frame_interpolation|rife_v4.26.safetensors|https://huggingface.co/Comfy-Org/Frame-Interpolation/resolve/main/frame_interpolation/rife_v4.26.safetensors|22674688"
    "LLM/GGUF|qwen35-9b-heretic-forge-Q6_K.gguf|https://huggingface.co/huchukato/qwen35-9b-heretic-forge-GGUF/resolve/main/qwen35-9b-heretic-forge-Q6_K.gguf|8300000000"
    "LLM/GGUF|mmproj-BF16.gguf|https://huggingface.co/huchukato/qwen35-9b-heretic-forge-GGUF/resolve/main/mmproj-BF16.gguf|900000000"
)
SINGULARITY_MODELS=(
    "diffusion_models|PRISM_DMAD_PDMD_int8.safetensors|https://huggingface.co/OliviaRossi/Minimax-h3_Singularity-x-10Eros-Max_PRISM/resolve/main/PRISM_DMAD_PDMD_int8.safetensors|19000000000"
)
RELAY_MODELS=(
    "diffusion_models|relayvsr_x2_lightx2v_int8_convrot.safetensors|https://huggingface.co/Comfy-Org/RelayVSR/resolve/main/diffusion_models/relayvsr_x2_lightx2v_int8_convrot.safetensors|5163295248"
    "vae|relayvsr_flash_vae_x2_fp32.safetensors|https://huggingface.co/Comfy-Org/RelayVSR/resolve/main/vae/relayvsr_flash_vae_x2_fp32.safetensors|127759464"
)

# Preserve the original encoder, FP16 video VAE and QwenVL-Mod GGUF pair.
# Download official FL2VA only on request; keep Ref2VA independently configurable.
H3_HF="https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main"
if [[ "$H3_FL2VA" == 1 ]]; then
    LARGE_MODELS+=("diffusion_models|minimax_h3_fl2va_pruned_int8_convrot.safetensors|$H3_HF/diffusion_models/minimax_h3_fl2va_pruned_int8_convrot.safetensors|21000000000")
fi
LARGE_MODELS+=(
    "latent_upscale_models|minimax_h3_latent_upscaler_3d_v1_bf16.safetensors|$H3_HF/latent_upscale_models/minimax_h3_latent_upscaler_3d_v1_bf16.safetensors|700000000"
)
if [[ "$H3_R2V" == 1 ]]; then
    LARGE_MODELS+=("diffusion_models|minimax_h3_ref2va_pruned_int8_convrot.safetensors|$H3_HF/diffusion_models/minimax_h3_ref2va_pruned_int8_convrot.safetensors|21000000000")
fi
if [[ "$H3_TURBO" == 1 ]]; then
    LARGE_MODELS+=("loras|minimax_h3_fl2v_turbo_8step_v1.0_comfyui_bf16.safetensors|$H3_HF/loras/minimax_h3_fl2v_turbo_8step_v1.0_comfyui_bf16.safetensors|1960000000")
    if [[ "$H3_R2V" == 1 ]]; then
        LARGE_MODELS+=("loras|minimax_h3_ref2v_turbo_4step_v0.1_comfyui_bf16.safetensors|$H3_HF/loras/minimax_h3_ref2v_turbo_4step_v0.1_comfyui_bf16.safetensors|1960000000")
    fi
fi
if [[ "$H3_SINGULARITY" == 1 ]]; then LARGE_MODELS+=("${SINGULARITY_MODELS[@]}"); fi
if [[ "$H3_RELAYVSR" == 1 ]]; then LARGE_MODELS+=("${RELAY_MODELS[@]}"); fi
# Background removal and segmentation for reference-video workflows / Forge Detailer.
if [[ "$H3_REF_TOOLS" == 1 ]]; then
    LARGE_MODELS+=(
        "checkpoints|sam3.1_multiplex_fp16.safetensors|https://huggingface.co/Comfy-Org/sam3.1/resolve/main/checkpoints/sam3.1_multiplex_fp16.safetensors|1745546848"
        "background_removal|birefnet_v2_dis5k_bf16.safetensors|https://huggingface.co/Comfy-Org/BiRefNet-v2/resolve/main/background_removal/birefnet_v2_dis5k_bf16.safetensors|600000000"
    )
fi

# Temporal TAEH3, not the smaller 2D preview model with the same filename.
TAE_URL="https://github.com/madebyollin/taehv/raw/62f7591f59dfbb4c3c02b7a621d180a9eeaba26c/safetensors/taeh3.safetensors"
TAE_SHA="4fd022bfcab08772fe0536b17ea1a3bbb5625be11e397868d1c5d891863d4c13"

NG_WF_BASE="https://raw.githubusercontent.com/huchukato/ComfyUI-MiniMaxH3-Director-Enhanced/main/example_workflows"
NG_WF_FILES=(
    "H3 Director - 1 Text to video.json"
    "H3 Director - 2 Characters and voice.json"
    "H3 Director - 3 Music video.json"
    "H3 Director - 4 Shots from pictures.json"
    "H3 Director - 7 Control video.json"
    "H3 Director - 8 Inpaint (replace a figure).json"
    "H3 Director - 9 Custom sampling (advanced).json"
)
# Director's Pictures / Storyboard examples are deliberately excluded.

WILDCARD_BASE="https://raw.githubusercontent.com/huchukato/ComfyUI-Garage/master/wildcards"
WILDCARD_FILES=(mmh3/camera.yaml mmh3/music.yaml mmh3/style.yaml mmh3/vfx.yaml)

function selected_workflow() {
    [[ "$H3_DIRECTOR" == 1 || "$1" != *Director* ]] &&
    [[ "$H3_SINGULARITY" == 1 || "$1" != *Singularity* ]] &&
    [[ "$H3_R2V" == 1 || ( "$1" != *R2VA* && "$1" != *Ref2VA* ) ]]
}
function selected_node() {
    [[ "$H3_DIRECTOR" == 1 || "$1" != *MiniMaxH3-Director* ]]
}
function print_plan() {
    echo "Target: $COMFYUI_DIR"
    local total=0 entry subdir name url size
    for entry in "${LARGE_MODELS[@]}"; do
        IFS='|' read -r subdir name url size <<< "$entry"
        echo "MODEL: $subdir/$name"
        total=$((total+size))
    done
    echo "MODEL: vae_approx/taeh3.safetensors"
    echo "Estimated model bytes: $((total+22709752)) (approximate, not a validation threshold)"
    for url in "${NODES[@]}"; do if selected_node "$url"; then echo "NODE: $url"; fi; done
    for url in "${WORKFLOWS[@]}"; do if selected_workflow "$url"; then echo "WORKFLOW: $url"; fi; done
    if [[ "$H3_DIRECTOR" == 1 ]]; then printf 'DIRECTOR: %s\n' "${NG_WF_FILES[@]}"; fi
}
function retry() {
    local n=1
    until "$@"; do
        if (( n >= H3_ATTEMPTS )); then return 1; fi
        echo "Retry $n/$H3_ATTEMPTS after failure..." >&2
        sleep "$((n*5))"
        n=$((n+1))
    done
}
function pip_install() {
    "$H3_PYTHON" -m pip install --no-input --root-user-action=ignore --no-cache-dir "$@"
}
function check_relay_api() {
    [[ "$H3_RELAYVSR" == 1 ]] || return 0
    local wan="$COMFYUI_DIR/comfy_extras/nodes_wan.py"
    if [[ -f "$wan" ]] && grep -Eq '^class[[:space:]]+RelayVSRConditioning\b' "$wan"; then
        echo "RelayVSRConditioning class found in core (runtime compatibility still untested)."
    else
        echo "WARNING: RelayVSRConditioning missing from nodes_wan.py." >&2
        echo "ForgePack requires a compatible ComfyUI core; model downloads alone cannot fix this." >&2
        echo "Core is not automatically updated. Use a matched core/ForgePack version." >&2
        [[ "$H3_STRICT_RELAYVSR" == 0 ]] || return 1
    fi
}
function provisioning_get_nodes() {
    local repo dir path requirements branch
    mkdir -p "$COMFYUI_DIR/custom_nodes"
    for repo in "${NODES[@]}"; do
        selected_node "$repo" || continue
        dir="${repo##*/}"
        path="$COMFYUI_DIR/custom_nodes/$dir"
        requirements="$path/requirements.txt"
        if [[ ! -d "$path" ]]; then
            retry git clone --recursive "$repo" "$path"
        elif [[ "${AUTO_UPDATE,,}" != false ]] && [[ -z "$FORGEPACK_REF" || "$dir" != ComfyUI-ForgePack ]]; then
            branch=$(git -C "$path" symbolic-ref --short HEAD) || {
                echo "Detached node $dir; keeping current revision" >&2
                branch=""
            }
            if [[ -n "$branch" ]]; then
                retry git -C "$path" pull --ff-only origin "$branch"
            fi
        fi
        if [[ "$dir" == ComfyUI-ForgePack && -n "$FORGEPACK_REF" ]]; then
            retry git -C "$path" fetch origin "$FORGEPACK_REF"
            git -C "$path" checkout --detach FETCH_HEAD
            git -C "$path" submodule update --init --recursive
        fi
        if [[ -f "$requirements" ]]; then retry pip_install -r "$requirements"; fi
        echo "Node $dir: $(git -C "$path" rev-parse --short HEAD 2>/dev/null || echo unknown)"
    done
}
function provisioning_get_pip_packages() {
    # Preserve the author's CUDA 13.2 wheel, allow a known-good override.
    local wheel
    wheel="${LLAMA_CPP_WHEEL:-}"
    if [[ -z "$wheel" ]]; then
        wheel=$("$H3_PYTHON" -c 'import json,urllib.request; rels=json.load(urllib.request.urlopen("https://api.github.com/repos/JamePeng/llama-cpp-python/releases?per_page=30",timeout=15)); print(next((a["browser_download_url"] for r in rels for a in r["assets"] if "+cu132-" in a["name"] and "cp312" in a["name"] and a["name"].endswith("linux_x86_64.whl")),""))' 2>/dev/null || true)
        wheel="${wheel:-https://github.com/JamePeng/llama-cpp-python/releases/download/v0.4.10-cu132-linux-20261205/llama_cpp_python-0.4.10+cu132-cp312-cp312-linux_x86_64.whl}"
    fi
    # Install CUDA wheel after node requirements, preventing a CPU wheel replacing it.
    retry pip_install --force-reinstall --no-deps "$wheel"
    # Resolve missing wheel dependencies without force-reinstalling unrelated packages.
    retry pip_install "$wheel"
    retry pip_install 'huggingface_hub>=0.26,<2'
}
function download_public() {
    local url="$1" dest="$2" kind="$3" tmp="${2}.part"
    mkdir -p "$(dirname "$dest")" || return 1
    # Public GitHub assets: never attach HF_TOKEN or CIVITAI_TOKEN.
    retry curl --fail --location --silent --show-error --connect-timeout 20 \
        --max-time 180 --output "$tmp" "$url" || return 1
    case "$kind" in
      json) "$H3_PYTHON" -m json.tool "$tmp" >/dev/null || return 1 ;;
      yaml) "$H3_PYTHON" -c 'import sys,yaml; assert yaml.safe_load(open(sys.argv[1])) is not None' "$tmp" || return 1 ;;
    esac
    mv -f "$tmp" "$dest"
}
function provisioning_get_workflows() {
    local url rel base="$COMFYUI_DIR/user/default/workflows" wf wf_enc
    for url in "${WORKFLOWS[@]}"; do
        selected_workflow "$url" || continue
        rel="${url#*workflows/}"
        download_public "$url" "$base/$rel" json
    done
    if [[ "$H3_DIRECTOR" == 1 ]]; then
        for wf in "${NG_WF_FILES[@]}"; do
            wf_enc="${wf// /%20}"
            # Optional examples may be renamed upstream; don't stop the base workflow setup.
            if ! download_public "$NG_WF_BASE/$wf_enc" "$base/Director NG/$wf" json; then
                echo "WARNING: Director example unavailable: $wf" >&2
            fi
        done
    fi
    for wf in "${WILDCARD_FILES[@]}"; do
        if ! download_public "$WILDCARD_BASE/$wf" "$COMFYUI_DIR/custom_nodes/ComfyUI-TagForge/wildcards/$wf" yaml; then
            echo "WARNING: wildcard unavailable: $wf" >&2
        fi
    done
}
function download_large_models() {
    # One shared downloader for HF safetensors and GGUF; no CLI flags that vary by version.
    "$H3_PYTHON" - "${LARGE_MODELS[@]}" <<'PY'
import os, sys, re, time, hashlib
from pathlib import Path
from huggingface_hub import hf_hub_download, hf_hub_url, get_hf_file_metadata
from safetensors import safe_open

root=Path(os.environ["COMFYUI_DIR"])/"models"
stage=root/".h3-downloads"
attempts=int(os.environ["H3_ATTEMPTS"])
token=os.getenv("HF_TOKEN") or False
root.mkdir(parents=True, exist_ok=True)

def valid(path, size, digest):
    try:
        if not path.is_file() or path.stat().st_size != size: return False
        if path.suffix==".gguf":
            with path.open("rb") as f:
                if f.read(4)!=b"GGUF": return False
        else:
            with safe_open(str(path), framework="pt", device="cpu") as f:
                if not f.keys(): return False
        if digest:
            with path.open("rb") as f:
                return hashlib.file_digest(f,"sha256").hexdigest()==digest
        return True
    except Exception:
        return False

for entry in sys.argv[1:]:
    subdir,name,url,_=entry.split("|",3)
    m=re.fullmatch(r"https://huggingface\.co/([^/]+/[^/]+)/resolve/main/(.+)",url)
    if not m: raise SystemExit(f"Unsupported source: {name}")
    repo,rel=m.groups()
    dest=root/subdir/name
    dest.parent.mkdir(parents=True, exist_ok=True)
    for n in range(1,attempts+1):
        try:
            meta=get_hf_file_metadata(hf_hub_url(repo,rel),token=token)
            if not meta.size or not meta.commit_hash: raise RuntimeError("Missing remote metadata")
            digest=(meta.etag or "").strip('"').lower()
            if not re.fullmatch(r"[a-f0-9]{64}",digest): digest=None
            if valid(dest,meta.size,digest):
                print(f"OK existing: {name}",flush=True)
                break
            print(f"Downloading: {name} ({meta.size} bytes)",flush=True)
            file=Path(hf_hub_download(repo_id=repo,filename=rel,revision=meta.commit_hash,
                      local_dir=stage/repo,token=token))
            if not valid(file,meta.size,digest):
                file.unlink(missing_ok=True)
                raise RuntimeError("Integrity validation failed")
            os.replace(file,dest)
            print(f"OK downloaded: {name}",flush=True)
            break
        except Exception as exc:
            # Do not log signed URLs, credentials or HTTP headers.
            print(f"FAILED {name}, attempt {n}/{attempts}: {type(exc).__name__}",flush=True)
            if n==attempts: raise SystemExit(f"Provisioning failed: {name}. Re-run to resume.")
            time.sleep(min(60,5*2**(n-1)))
PY
}
function download_tae() {
    local dest="$COMFYUI_DIR/models/vae_approx/taeh3.safetensors"
    mkdir -p "$(dirname "$dest")"
    if [[ -f "$dest" ]] && printf '%s  %s\n' "$TAE_SHA" "$dest" | sha256sum --check --status; then
        echo "OK existing: temporal TAEH3"
        return
    fi
    retry curl --fail --location --silent --show-error --connect-timeout 20 \
        --max-time 180 --speed-limit 1024 --speed-time 30 --output "$dest.part" "$TAE_URL"
    printf '%s  %s\n' "$TAE_SHA" "$dest.part" | sha256sum --check --status || {
        rm -f "$dest.part"
        echo "TAEH3 checksum failed" >&2
        return 1
    }
    mv -f "$dest.part" "$dest"
}
function provisioning_get_apt_packages() {
    # Original template included aria2, also useful to the Civitai downloader.
    command -v aria2c >/dev/null 2>&1 && return 0
    local elevate=()
    if [[ "$(id -u)" != 0 ]]; then elevate=(sudo); fi
    retry "${elevate[@]}" apt-get update
    retry "${elevate[@]}" apt-get install -y aria2
}
function provisioning_start() {
    print_plan
    [[ "$H3_DRY_RUN" == 0 ]] || return 0
    [[ -x "$H3_PYTHON" && -f "$COMFYUI_DIR/main.py" ]] || {
        echo "Vast.ai ComfyUI or Python environment not found. Set COMFYUI_DIR/H3_PYTHON." >&2; return 1;
    }
    # Keep CUDA / torch / ComfyUI core from Vast's image; check the RelayVSR API before big downloads.
    check_relay_api
    provisioning_get_apt_packages
    provisioning_get_nodes
    provisioning_get_pip_packages
    provisioning_get_workflows
    download_tae
    download_large_models
    echo "Provisioning complete. Restart ComfyUI if it is already running."
}

if [[ "$H3_DRY_RUN" == 1 || ! -f /.noprovisioning ]]; then
    provisioning_start
fi
