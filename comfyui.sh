#!/usr/bin/env bash
# ComfyUI MMH3 on Modal — one-command launcher.
#
#   ./comfyui.sh start   Deploy (or wake) the app and print the URL
#   ./comfyui.sh stop    Stop all containers (GPU billing stops)
#   ./comfyui.sh logs    Tail app logs
#   ./comfyui.sh url     Print the URL
set -euo pipefail

APP_NAME="comfyui-mmh3"
URL="https://huchukato--comfyui-mmh3-comfyui.us-east.modal.run"
cd "$(dirname "$0")"

if command -v uv >/dev/null 2>&1; then
    MODAL="uv run modal"
elif command -v modal >/dev/null 2>&1; then
    MODAL="modal"
elif [ -x .venv/bin/modal ]; then
    MODAL=".venv/bin/modal"
else
    echo "modal CLI not found — creating .venv and installing it..."
    python3 -m venv .venv
    .venv/bin/pip install -q modal
    MODAL=".venv/bin/modal"
fi

ensure_auth() {
    if ! $MODAL profile current >/dev/null 2>&1; then
        echo "Modal auth needed — opening browser login..."
        $MODAL setup
    fi
}

case "${1:-}" in
    start)
        ensure_auth
        $MODAL deploy modal_app.py
        echo ""
        echo "ComfyUI MMH3: $URL"
        echo "First open = cold start (~2-3 min). Stop billing with: ./comfyui.sh stop"
        ;;
    stop)
        $MODAL app stop "$APP_NAME" -y
        echo "Stopped — GPU billing off. Models stay on the volume."
        ;;
    logs)
        $MODAL app logs "$APP_NAME"
        ;;
    url)
        echo "$URL"
        ;;
    *)
        echo "Usage: ./comfyui.sh {start|stop|logs|url}" >&2
        exit 1
        ;;
esac
