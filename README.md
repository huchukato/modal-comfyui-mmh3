![ComfyUI MiniMax H3 on Modal](img/banner.jpg)

# ComfyUI - MiniMax H3 on Modal

[![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Windows%20%7C%20Linux-blue)](#-quick-start)
[![Modal](https://img.shields.io/badge/Modal-Serverless%20GPU-7c5cff)](https://modal.com)
[![GPU](https://img.shields.io/badge/GPU-L40S%2048GB-009688)](#%EF%B8%8F-requirements)
[![Discord](https://img.shields.io/discord/1578889783093231737?style=for-the-badge&logo=discord&logoColor=white&label=Discord&color=7c5cff)](https://discord.gg/kFJ26Hvazm) [![Ko-fi](https://img.shields.io/badge/Ko--fi-Support%20me-7c5cff?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/S6S21U9QDE)

The `huchukato/comfyui-qwenvl-runpod:cu13-mmh3` image deployed as an
interactive ComfyUI on [Modal](https://modal.com) — QwenVL-Mod + MiniMax H3
video+audio with Qwen3.5 auto-prompting, same node packs and models as the
RunPod template, in your browser, billed per GPU-second.

> Want the headless worker instead — same ComfyUI driven by the ForgeHub API
> protocol (`POST /run` + `GET /status`), for [ForgeHub](https://github.com/huchukato/ForgeHub)?
> That's [`huchukato/comfyui-modal-serverless`](https://github.com/huchukato/comfyui-modal-serverless).

---

## 🚀 Quick Start

No git? Grab the [latest release ZIP](https://github.com/huchukato/modal-comfyui-mmh3/releases/latest) and unzip it. Then:

```bash
./comfyui.sh start     # macOS / Linux
comfyui.bat start      # Windows
```

The script bootstraps the `modal` CLI (uv, PATH, or a local `.venv`), runs
browser auth on first use, deploys the app and prints the URL
(`https://<you>--comfyui-mmh3-comfyui.<region>.modal.run`).

Open the URL → full ComfyUI on an **L40S** container. First open = cold
start ~2-3 min; on first ever boot ~94 GB of models download in the
background (`/workspace/model-download.log`) and persist on the Volume.

```bash
./comfyui.sh stop      # stop all containers — GPU billing off
./comfyui.sh logs      # tail app logs
./comfyui.sh url       # print the URL
```

## 📦 What's Included

### Custom Nodes
QwenVL-Mod, **MiniMaxH3 Director Enhanced (nodi NG)**, Pixaroma,
PerfectVideoResolution, RIFE-TRT-Auto, Upscaler-TRT-Auto, HuggingFace,
TagForge, VideoHelperSuite, rgthree, Easy-Use, Impact-Pack, Civicomfy,
Gallery, Manager.

### Workflows (downloaded at first boot)
- **MiniMax H3** (6): Turbo I2VA / FL2VA / T2VA / R2VA, Singularity-R2VA, Director-Native (`*-Qwen3.5.json`)
- **H3-Image** (2): Txt2Img, Edit
- **Director NG** (9): Text to video, Characters and voice, Music video, Shots from pictures, Pictures, Storyboard, Control video, Inpaint, Custom sampling
- **Pony** (1) · **Utils** (3)

### Models auto-downloaded at first boot (~94 GB, persistent Volume)

| Subfolder | Model | Size |
|---|---|---|
| `diffusion_models` | `PRISM_DMAD_PDMD_int8` ⭐ · `Sulphur3 TriPRISM dmad_pdmd` | ~39 GB |
| `diffusion_models` | `minimax_h3_image_pruned_int8` (T2I/Edit) | ~20 GB |
| `text_encoders` | `qwen3vl_32b_heretic_minimax_h3_nvfp4` | ~15 GB |
| `vae` | video fp16 + audio fp32 + image fp16 | ~6.9 GB |
| `loras` | `h3_character_swap_v1.5` · `mmh3-cinematic-lora-v2` | ~0.3 GB |
| `vae_approx`+`LLM/GGUF` | `taeh3` preview · Qwen3.5-9B+mmproj | ~9.5 GB |
| `tensorrt/*` | RIFE+Upscaler prebuilt ~2 GB · `upscale_models` 4xUltrasharp |

> ComfyUI starts immediately; models download in background. The Modal
> Volume keeps ComfyUI, models and outputs across deploys — no re-download.

## 🛠️ Requirements

- **Modal account** + a **payment method on file** (required for GPU even on the free tier)
- **GPU**: L40S (48 GB) by default — change with `FORGE_GPU` (H100 / A100-80GB / RTX-PRO-6000 all work)
- Starter plan **$30/month compute credit** ≈ ~15 h of L40S

## 🧩 Model chain

`UNETLoader` → `ModelAttentionBackend` (Kitchen) → `BlockSparseAttention` → sampler (sigma shift bypassed on integrated-turbo checkpoints)

## 🎚️ Preset table (steps / sampler / scheduler / shift V-A)

CFG is always 1.0 (`BasicGuider`). No LoRA: the turbo is in the checkpoint.

| Preset | Steps | Sampler + Scheduler | Shift V/A |
|---|---|---|---|
| **PRISM** ⭐ | 8 | euler + beta57 (lcm ok) | 12.0/3.0 |
| **TriPRISM (Sulphur3, dmad_pdmd)** | 6–8 | lcm + beta57 | 12.0/3.0 |
| H3-Image T2I/Edit | 6 | euler + simple | — |

> `beta57` ships with the Director node (vendored scheduler): ~10–25% extra sharpness over `beta`. On TriPRISM **lcm is required for audio**.

## 🎬 Prompting Notes

- Preset **MiniMax H3 NSFW (5/10/15s)** · native audio: describe the sounds
- **768px** short edge, ≤1344px, multiples of 32 · no direct 1080p
- RIFE `1/1`; Upscaler `2/2`

---

## ⚙️ How it works

Modal doesn't run Docker — it runs the image's `ENTRYPOINT` and expects it
to `exec "$@"` so the Modal runner can invoke the Function. The pod
entrypoint doesn't, so `scripts/modal-entrypoint.sh` swaps in a 2-line
shim; no new image build needed. The Function then spawns
`scripts/start-modal.sh`: baked→workspace copy, venv, model downloads,
the permessage-deflate websocket patch (Modal's proxy kills compressed
`/ws`), the `/userdata/{file:.*}` route patch (nested workflows), then
`main.py --listen 0.0.0.0 --port 8188` behind `@modal.web_server(8188)`.

Differences vs the pod template: no SSH / Jupyter / FileBrowser, and
`ComfyUI-RunpodDirect` is stripped (pod-only features).

### Manual commands

```bash
pip install modal && modal setup   # one-time auth
modal deploy modal_app.py          # deploy, prints the URL
modal app stop comfyui-mmh3        # stop billing
modal serve modal_app.py           # dev mode (URL dies with the command)
```

### Env overrides

| Var | Default | What |
|---|---|---|
| `FORGE_IMAGE` | `huchukato/comfyui-qwenvl-runpod:cu13-mmh3` | Base image |
| `FORGE_GPU` | `L40S` | Modal GPU type |
| `FORGE_VOLUME` | `comfyui-forge-workspace` | Modal Volume name |

## Layout

| Path | What |
| --- | --- |
| `modal_app.py` | Modal app: registry image + volume + `web_server(8188)` |
| `comfyui.sh` / `comfyui.bat` | One-command start/stop/logs/url |
| `scripts/modal-entrypoint.sh` | `exec "$@"` shim — required image ENTRYPOINT for Modal |
| `scripts/start-modal.sh` | Pod start trimmed for Modal: baked→workspace, venv, patches, `main.py` |
