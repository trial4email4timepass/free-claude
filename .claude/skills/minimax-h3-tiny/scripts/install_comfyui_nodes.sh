#!/usr/bin/env bash
# Install the H3-Tiny ComfyUI custom nodes (vendored in ../comfyui-nodes) into a ComfyUI checkout.
# Usage: install_comfyui_nodes.sh /path/to/ComfyUI [--copy]
# Default is a symlink (updates with this repo); --copy makes an independent copy.
set -euo pipefail

COMFY="${1:-}"
MODE="${2:-}"
if [[ -z "$COMFY" || ! -d "$COMFY" ]]; then
  echo "usage: $0 /path/to/ComfyUI [--copy]" >&2
  exit 2
fi
if [[ ! -d "$COMFY/custom_nodes" ]]; then
  echo "error: $COMFY/custom_nodes not found - is this a ComfyUI checkout?" >&2
  exit 1
fi
if [[ ! -d "$COMFY/comfy/ldm/minimax" ]]; then
  echo "warning: $COMFY/comfy/ldm/minimax is missing; this ComfyUI may predate native MiniMax H3 support. Update ComfyUI first." >&2
fi

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../comfyui-nodes" && pwd)"
DEST="$COMFY/custom_nodes/ComfyUI-MiniMax-H3-Tiny"

if [[ -e "$DEST" || -L "$DEST" ]]; then
  echo "error: $DEST already exists; remove it first if you want to reinstall." >&2
  exit 1
fi

if [[ "$MODE" == "--copy" ]]; then
  cp -r "$SRC" "$DEST"
  echo "copied H3-Tiny nodes to $DEST"
else
  ln -s "$SRC" "$DEST"
  echo "linked $DEST -> $SRC"
fi
echo "Restart ComfyUI. New nodes: 'H3-Tiny Few-Step Loader' and 'H3-Tiny Few-Step Sigmas'."
