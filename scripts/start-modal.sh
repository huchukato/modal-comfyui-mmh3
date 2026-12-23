#!/bin/bash
# Trimmed version of the RunPod pod start.sh — skips sshd, Jupyter,
# filebrowser and the serverless handler. Copies the baked ComfyUI into
# the persistent workspace volume, kicks off model downloads, starts the
# ComfyUI web server on 0.0.0.0:8188.
set -e
echo "===== MODAL-START-MARKER ====="

# Idempotent: the entrypoint and the web_server function may both launch us.
if pgrep -f "main.py.*8188" > /dev/null 2>&1; then
    echo "ComfyUI already running — exiting"
    exit 0
fi

COMFYUI_DIR="/workspace/runpod-slim/ComfyUI"
BAKED_COMFYUI_DIR="/opt/comfyui-baked"
VENV_DIR="$COMFYUI_DIR/.venv-${VENV_SUFFIX:-cu130}"

# Modal Volumes only mount on empty paths — the image's /workspace is not.
# The volume lives at /data and /workspace/runpod-slim links into it so all
# the image-internal paths (downloads, workflows, models) keep working.
mkdir -p /workspace /data/runpod-slim
rm -rf /workspace/runpod-slim
ln -sfn /data/runpod-slim /workspace/runpod-slim

if [ ! -d "$COMFYUI_DIR" ]; then
    echo "First-time setup: copying baked ComfyUI to workspace..."
    cp -r "$BAKED_COMFYUI_DIR" "$COMFYUI_DIR"
fi

# ComfyUI-RunpodDirect is pod-only (RunPod volumes/direct URLs) — dead
# weight on Modal. It's baked in the image, so strip it every boot.
rm -rf "$COMFYUI_DIR/custom_nodes/ComfyUI-RunpodDirect"

# Modal's add_python shadows /usr/local/bin/python3.12 with its own client
# python — create the venv from the image's apt python so --system-site-packages
# sees the baked torch/PIL in /usr/local/lib/python3.12/dist-packages.
if [ ! -f "$VENV_DIR/bin/activate" ]; then
    rm -rf "$VENV_DIR"
    cd "$COMFYUI_DIR"
    /usr/bin/python3.12 -m venv --system-site-packages "$VENV_DIR"
fi
source "$VENV_DIR/bin/activate"
/usr/bin/python3.12 -c "import torch, PIL; print('MODAL-CHECK: torch', torch.__version__, 'cuda', torch.cuda.is_available())" || true

MANAGER_CONFIG="$COMFYUI_DIR/user/__manager/config.ini"
mkdir -p "$(dirname "$MANAGER_CONFIG")"
if [ ! -f "$MANAGER_CONFIG" ]; then
    printf '[default]\nuse_uv = False\n' > "$MANAGER_CONFIG"
elif ! grep -q "use_uv" "$MANAGER_CONFIG"; then
    echo "use_uv = False" >> "$MANAGER_CONFIG"
fi

# Background downloads (baked into the image): ~94GB of models on first
# boot, plus the latest workflow JSONs once ComfyUI is up.
if [ -x /usr/local/bin/download-minimax-h3-models.sh ]; then
    nohup /usr/local/bin/download-minimax-h3-models.sh > /workspace/model-download.log 2>&1 &
fi
if [ -x /usr/local/bin/download-minimax-workflows.sh ]; then
    nohup /usr/local/bin/download-minimax-workflows.sh > /workspace/workflow-download.log 2>&1 &
fi

cd "$COMFYUI_DIR"

# Modal's proxy can't handle permessage-deflate websockets — /ws would
# connect then get killed, leaving the GUI dead. Disable compression in
# server.py (idempotent: the pattern stops matching once patched).
sed -i 's/web\.WebSocketResponse()/web.WebSocketResponse(compress=False)/' server.py

# /userdata/{file} only matches one path segment — nested workflow files
# (workflows/minimax/...json) 404 and can't be opened in the GUI. Same
# patch hndrr applies: allow the file/dest params to span directories.
sed -i 's|/userdata/{file}|/userdata/{file:.*}|g; s|/userdata/{file:\.\*}/move/{dest}|/userdata/{file:.*}/move/{dest:.*}|' app/user_manager.py

exec python main.py --listen 0.0.0.0 --port 8188 --enable-cors-header
