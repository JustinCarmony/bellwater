#!/usr/bin/env python3
"""Generate rich warm-sepia contact AO shadow and subtle cold-press watercolor paper grain."""
from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
UI_DIR = ROOT / "assets" / "ui"


def build_contact_shadow() -> None:
    """Rich two-stage contact AO ellipse: crisp dark core right under soles + soft sepia falloff."""
    w, h = 160, 72
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx - (w - 1) * 0.5) / (w * 0.46)
    ny = (yy - (h - 1) * 0.5) / (h * 0.44)
    r2 = nx * nx + ny * ny

    # Inner tight boot-contact core + softer ambient occlusion penumbra
    core = np.exp(-r2 * 4.2) * 0.54
    penumbra = np.exp(-r2 * 1.45) * 0.32
    alpha = np.clip(core + penumbra, 0.0, 0.78)
    alpha[r2 > 1.35] = 0.0
    # Smooth radial edge taper
    edge = np.clip((1.35 - r2) / 0.45, 0.0, 1.0)
    alpha = alpha * edge

    out = np.zeros((h, w, 4), dtype=np.uint8)
    # Warm dark umber-sepia matching Mediterranean watercolor shadows (#20140B)
    out[:, :, 0] = 32
    out[:, :, 1] = 20
    out[:, :, 2] = 11
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(UI_DIR / "shadow_ellipse.png")
    print(f"Built rich contact shadow: {UI_DIR / 'shadow_ellipse.png'} (peak alpha={int(out[:,:,3].max())})")


def build_watercolor_paper_grain() -> None:
    """Subtle cold-press watercolor paper grain (512x512 seamless) for unified canvas integration."""
    rng = np.random.default_rng(42)
    size = 512
    # Multi-frequency smooth value noise (tileable via FFT low-pass)
    white = rng.standard_normal((size, size))
    fft = np.fft.fft2(white)
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    freq = np.sqrt(fx * fx + fy * fy)
    # Band-pass emphasizing watercolor paper tooth (fine + medium fiber)
    filt = np.exp(-((freq - 0.09) ** 2) / (2.0 * 0.08 ** 2)) + 0.55 * np.exp(-(freq ** 2) / (2.0 * 0.025 ** 2))
    filt[0, 0] = 0.0
    tooth = np.real(np.fft.ifft2(fft * filt))
    tooth = (tooth - tooth.mean()) / (tooth.std() + 1e-6)

    # Slight warm-cream paper tone centered near neutral white for subtle multiply/overlay blending
    val = np.clip(246.0 + tooth * 11.0, 212.0, 255.0)
    out = np.zeros((size, size, 4), dtype=np.uint8)
    out[:, :, 0] = np.clip(val, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip(val - 3.0, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip(val - 9.0, 0, 255).astype(np.uint8)
    out[:, :, 3] = 255
    Image.fromarray(out, "RGBA").save(UI_DIR / "watercolor_paper_grain.png")
    print(f"Built watercolor paper grain: {UI_DIR / 'watercolor_paper_grain.png'}")


if __name__ == "__main__":
    build_contact_shadow()
    build_watercolor_paper_grain()
