---
name: minimax-h3-tiny
description: Set up and run H3-Tiny, the pruned MiniMax H3 video+audio generator (33B -> 17B / 14B), in ComfyUI or with the diffusers inference script. Use when the user wants to generate video with synchronized audio from text, reference images, or first/last frames using H3-Tiny / MiniMax-H3-Tiny, install its ComfyUI nodes, pick a checkpoint (17B pruned, 17B few-step, 14B OKD, FL2VA/T2VA, INT8), convert or quantize checkpoints, or prune MiniMax H3 themselves.
metadata:
  short-description: Run H3-Tiny (pruned MiniMax H3) in ComfyUI or diffusers
  upstream: https://github.com/fuyi25/MiniMax-H3-Tiny
  upstream-commit: 408d92a
---

# H3-Tiny (pruned MiniMax H3)

H3-Tiny is a structurally pruned MiniMax H3: joint **video + synchronized audio** generation from text and reference
images, at about half the size (33.1B -> 17.1B with no training; 14.0B after FFN narrowing + distillation).
Upstream: <https://github.com/fuyi25/MiniMax-H3-Tiny> (code Apache-2.0). Weights: <https://huggingface.co/H3-Tiny>,
under the **MiniMax H3 Community License** (they are Model Derivatives of MiniMax H3) — remind the user of this when
they plan to redistribute or use outputs commercially.

This skill folder vendors the upstream ComfyUI custom nodes (`comfyui-nodes/__init__.py`, Apache-2.0, see `LICENSE`
and `NOTICE`) and an installer (`scripts/install_comfyui_nodes.sh`).

## Hardware reality check (say this up front)

- Needs an NVIDIA GPU. A cloud container without a GPU cannot run inference — offer to prepare commands/workflows
  instead, or to attach the user's own machine.
- diffusers script: ~110 GB VRAM, or `--offload` for smaller GPUs (slow).
- ComfyUI bf16: DiT ~33 GB VRAM; **INT8** (`*_int8_convrot.safetensors`): ~17 GB at the same speed
  (measured at 1344x768, 243 frames, one H200). Text encoder and VAEs need memory on top of this.
- Checkpoint files are 15–35 GB each; check free disk before downloading.

## Pick a checkpoint

| Want | Checkpoint (HF repo `H3-Tiny/...`) | ComfyUI file | Steps |
|---|---|---|---|
| Reference images -> video, best quality/size | `MiniMax-H3-Tiny-17B-Pruned-Ref2VA` | `minimax_h3_tiny_17b_ref2va_bf16.safetensors` | 50 |
| Fast reference -> video | `MiniMax-H3-Tiny-17B-FewStep-Ref2VA-v0.1` | `minimax_h3_tiny_17b_fewstep_ref2va_bf16.safetensors` | 6 (>=4) — **needs this skill's nodes** |
| Smallest | `MiniMax-H3-Tiny-14B-OKD-Ref2VA-v0.1` | `minimax_h3_tiny_14b_okd_ref2va_bf16.safetensors` | 50 |
| First+last frame (FL2VA) or text only (T2VA) | `MiniMax-H3-Tiny-17B-Pruned-FL2VA` | `minimax_h3_tiny_17b_fl2va_bf16.safetensors` | 50 |
| Low VRAM | any of the above | same name with `_int8_convrot` instead of `_bf16` | same |

All ComfyUI files live in <https://huggingface.co/H3-Tiny/MiniMax-H3-Tiny-ComfyUI>.

## Path A — ComfyUI (recommended)

Requires a ComfyUI recent enough to have native MiniMax H3 support (`comfy/ldm/minimax/` exists).

1. Download the chosen file into `ComfyUI/models/diffusion_models/`, e.g.
   ```bash
   huggingface-cli download H3-Tiny/MiniMax-H3-Tiny-ComfyUI minimax_h3_tiny_17b_ref2va_int8_convrot.safetensors \
       --local-dir ComfyUI/models/diffusion_models
   ```
2. Get the text encoder and VAEs from <https://huggingface.co/Comfy-Org/MiniMax-H3> into the matching
   `ComfyUI/models/` folders (follow that repo's layout).
3. Install the H3-Tiny nodes — required for the **few-step** checkpoint, and for **INT8 with
   `--enable-triton-backend`** (they split oversized INT8 Triton calls that otherwise give noisy frames on long clips);
   harmless otherwise:
   ```bash
   bash .claude/skills/minimax-h3-tiny/scripts/install_comfyui_nodes.sh /path/to/ComfyUI   # add --copy to copy instead of symlink
   ```
   Restart ComfyUI.
4. Build the workflow:
   - **Full-step (17B pruned, 14B OKD, FL2VA):** `Load Diffusion Model` -> *MiniMax H3 Reference to Video*
     (Ref2VA) or *MiniMax H3 Image to Video* (FL2VA with first/last frames; T2VA with none). Sample with
     **50 steps, `simple` scheduler, no CFG (`BasicGuider`)**, and **without** the turbo LoRA.
   - **Few-step 17B:** replace `Load Diffusion Model` with **H3-Tiny Few-Step Loader**; feed sigmas from
     **H3-Tiny Few-Step Sigmas** (6 by default, 4+ works) into `SamplerCustomAdvanced` with the **`euler`** sampler and
     **`BasicGuider`**. Do not use another scheduler — the student was trained on this exact grid
     (`linspace(1, 0, steps+1)` at shift 12).

## Path B — diffusers script

```bash
git clone https://github.com/fuyi25/MiniMax-H3-Tiny && cd MiniMax-H3-Tiny
pip install -e .            # torch>=2.6, torchaudio, diffusers>=0.42, safetensors, transformers
pip install -e .[fa3]       # optional: FlashAttention-3 on Hopper
huggingface-cli download H3-Tiny/MiniMax-H3-Tiny-17B-FewStep-Ref2VA-v0.1 --local-dir ckpt/MiniMax-H3-Tiny-17B-FewStep-Ref2VA-v0.1
```

The official MiniMax H3 checkpoint in diffusers format is also required (text encoder, VAEs, processors), passed as
`--base-model`.

```bash
# Ref2VA: name references <Picture 1>, <Picture 2>, ... in the order given
python scripts/infer.py --weights ckpt/MiniMax-H3-Tiny-17B-FewStep-Ref2VA-v0.1 --base-model /models/MiniMax-H3 \
    --prompt "<Picture 1> ..." --references ref1.png --num-frames 124 --out outputs/
# FL2VA / T2VA
python scripts/infer.py --weights ckpt/MiniMax-H3-Tiny-17B-Pruned-FL2VA --base-model /models/MiniMax-H3 --workflow fl2va \
    --image first.png --last-image last.png --prompt "For the target video, at 0.00 seconds ..." --num-frames 124 --out outputs/
python scripts/infer.py --weights ckpt/MiniMax-H3-Tiny-17B-Pruned-FL2VA --base-model /models/MiniMax-H3 --workflow t2va \
    --prompt "integrated_multimodal_description: ..." --num-frames 124 --out outputs/
```

Useful flags: `--num-frames` must be `17n + 5` at 24 fps (124 ≈ 5.2 s, 243 ≈ 10.1 s); `--steps` (default 50 full-step,
6 few-step; `4` faster, `8` more detail); `--height/--width`; `--seed` (default 1234); `--offload`;
`--attention auto|fa3|sdpa`; batch with `--cases cases.jsonl` and `--shard/--num-shards`.

## Converting / quantizing / pruning yourself

```bash
python scripts/convert_comfyui.py --src ckpt/MiniMax-H3-Tiny-17B-Pruned-Ref2VA --out minimax_h3_tiny_17b_ref2va_bf16.safetensors
python scripts/quantize_comfyui_int8.py --src minimax_h3_tiny_17b_ref2va_bf16.safetensors --out minimax_h3_tiny_17b_ref2va_int8_convrot.safetensors
# 33B -> 17B with the released plan (no calibration clips needed), ~80 GB GPU:
python scripts/prune_depth.py --base /models/MiniMax-H3/transformer_ref --drop 6 7 8 9 10 11 13 15 --out ckpt/h3tiny-17b
```

Calibration-based pruning (`prepare_samples.py` -> `prune_depth.py` -> `prune_width.py`) is documented in the upstream
README's "Pruning" section; read it there before running. OKD recovery and few-step training code are not released.

## Troubleshooting

- **Few-step output is blurry/garbage in ComfyUI** -> loaded with stock `Load Diffusion Model` or wrong sigmas; use both
  H3-Tiny nodes, `euler`, `BasicGuider`.
- **Noisy frames on long INT8 clips with `--enable-triton-backend`** -> install the H3-Tiny nodes (they patch this on load).
- **Washed-out / over-sharpened full-step output** -> CFG or turbo LoRA left on; use `BasicGuider`, no LoRA, 50 steps.
- **`ModuleNotFoundError: comfy.ldm.minimax`** when loading nodes -> ComfyUI too old; update it.
- **CUDA OOM** -> switch to the INT8 file (ComfyUI) or `--offload` (diffusers), or lower frames/resolution.
