"""ComfyUI MMH3 on Modal — our pod image served as interactive ComfyUI.

Deploy:  modal deploy modal_app.py
Dev:     modal serve  modal_app.py
Stop:    modal app stop comfyui-mmh3
"""

import os

import modal

IMAGE_REF = os.environ.get("FORGE_IMAGE", "huchukato/comfyui-qwenvl-runpod:cu13-mmh3")
GPU = os.environ.get("FORGE_GPU", "L40S")
# Volume keeps the old name so the ~80GB of models already downloaded are reused.
VOLUME_NAME = os.environ.get("FORGE_VOLUME", "comfyui-forge-workspace")

app = modal.App("comfyui-mmh3")

# Modal runs the image ENTRYPOINT and expects it to `exec "$@"` so the Modal
# runner (which invokes the function) actually starts — the pod entrypoint
# ignores it, so we swap in a thin shim. The real setup happens in the
# function via scripts/start-modal.sh.
image = (
    modal.Image.from_registry(IMAGE_REF, add_python="3.12")
    .add_local_file("scripts/modal-entrypoint.sh", "/usr/local/bin/custom-entrypoint.sh", copy=True)
    .add_local_file("scripts/start-modal.sh", "/start-modal.sh", copy=True)
)

workspace = modal.Volume.from_name(VOLUME_NAME, create_if_missing=True)


@app.function(
    image=image,
    gpu=GPU,
    volumes={"/data": workspace},
    timeout=8 * 60 * 60,
    max_containers=1,
    scaledown_window=300,
)
@modal.concurrent(max_inputs=10)
@modal.web_server(8188, startup_timeout=300)
def comfyui():
    import subprocess

    subprocess.Popen(["bash", "/start-modal.sh"])
