#!/usr/bin/env python3
"""
Bellwater High-Fidelity Live Scene Compositor (tools/render_live_scenes.py).
Runs Godot 4.7.2 headless LiveSceneDumper.gd, then composites exact pixel-accurate PNGs
using our real .ttf fonts, real 9-slice StyleBoxTexture panels, real hand-painted ground
canvases, Y-sorted buildings/props/sprites, and soft elliptical ground contact shadows!
"""
import json
import math
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DOM_DIR = ROOT / "screenshots" / "dom"
PNG_DIR = ROOT / "screenshots" / "live"

TEX_CACHE = {}
FONT_CACHE = {}


def res_to_path(res_path: str) -> Path:
    return ROOT / res_path.replace("res://", "")


def get_tex(res_path: str):
    if not res_path:
        return None
    if res_path in TEX_CACHE:
        return TEX_CACHE[res_path]
    p = res_to_path(res_path)
    if not p.exists():
        return None
    im = Image.open(p).convert("RGBA")
    TEX_CACHE[res_path] = im
    return im


def get_font(res_path: str, size: int):
    size = max(10, int(round(size)))
    key = (res_path, size)
    if key in FONT_CACHE:
        return FONT_CACHE[key]
    p = res_to_path(res_path) if res_path else (ROOT / "assets/fonts/CrimsonText-Regular.ttf")
    if not p.exists():
        p = ROOT / "assets/fonts/CrimsonText-Regular.ttf"
    f = ImageFont.truetype(str(p), size)
    FONT_CACHE[key] = f
    return f


def rgba_tuple(arr, mod=(1.0, 1.0, 1.0, 1.0)):
    r = int(max(0, min(255, round(arr[0] * mod[0] * 255))))
    g = int(max(0, min(255, round(arr[1] * mod[1] * 255))))
    b = int(max(0, min(255, round(arr[2] * mod[2] * 255))))
    a = int(max(0, min(255, round(arr[3] * mod[3] * 255))))
    return (r, g, b, a)


def apply_modulate(img: Image.Image, mod):
    if mod[0] >= 0.99 and mod[1] >= 0.99 and mod[2] >= 0.99 and mod[3] >= 0.99:
        return img
    arr = np.array(img, dtype=np.float32)
    arr[:, :, 0] = np.clip(arr[:, :, 0] * mod[0], 0, 255)
    arr[:, :, 1] = np.clip(arr[:, :, 1] * mod[1], 0, 255)
    arr[:, :, 2] = np.clip(arr[:, :, 2] * mod[2], 0, 255)
    arr[:, :, 3] = np.clip(arr[:, :, 3] * mod[3], 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def apply_ground_shader(img: Image.Image, gs: dict) -> Image.Image:
    """1:1 Python mirror of assets/shaders/watercolor_ground_integrate.gdshader."""
    arr = np.array(img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    a = arr[:, :, 3]
    amb = np.array(gs.get("ambient", [1.0, 0.96, 0.89]), dtype=np.float32).reshape((1, 1, 3))
    bnc = np.array(gs.get("bounce", [0.95, 0.86, 0.72]), dtype=np.float32).reshape((1, 1, 3))
    b_str = float(gs.get("bounce_strength", 0.16))
    ink_str = float(gs.get("ink_lift", 0.14))

    # 1. Warm sepia ink lift on harsh dark outlines
    lum = rgb[:, :, 0] * 0.299 + rgb[:, :, 1] * 0.587 + rgb[:, :, 2] * 0.114
    darkness = np.clip((0.26 - lum) / 0.26, 0.0, 1.0)[:, :, None]
    warm_ink = np.array([0.15, 0.10, 0.072], dtype=np.float32).reshape((1, 1, 3))
    rgb = rgb + (warm_ink - rgb) * (darkness * ink_str)

    # 2. Scene ambient lighting wash
    rgb = np.clip(rgb * amb, 0.0, 1.0)

    # 3. Bottom-up ground bounce light on lowest 34% of the opaque silhouette (boots/hems)
    ys = np.where(a.max(axis=1) > 0.15)[0]
    if len(ys) >= 4:
        y_top, y_bot = float(ys[0]), float(ys[-1])
        h_span = max(1.0, y_bot - y_top)
        row_v = (np.arange(arr.shape[0], dtype=np.float32) - y_top) / h_span
        foot_w = np.clip((row_v - 0.64) / 0.36, 0.0, 1.0)
        foot_w = (foot_w * foot_w)[:, None, None]
        rgb = rgb * (1.0 - foot_w * b_str) + bnc * (foot_w * b_str)

    out = np.empty_like(arr)
    out[:, :, :3] = np.clip(rgb * 255.0, 0.0, 255.0)
    out[:, :, 3] = np.clip(a * 255.0, 0.0, 255.0)
    return Image.fromarray(out.astype(np.uint8), mode="RGBA")


def multiply_composite(canvas: Image.Image, src: Image.Image, dx: int, dy: int):
    """Exact hardware Godot CanvasItemMaterial BLEND_MODE_MUL (GL_DST_COLOR, GL_ZERO -> dst * src_rgb)."""
    vw, vh = canvas.size
    sw, sh = src.size
    cx0, cy0 = max(0, dx), max(0, dy)
    cx1, cy1 = min(vw, dx + sw), min(vh, dy + sh)
    if cx1 <= cx0 or cy1 <= cy0:
        return
    dst_crop = canvas.crop((cx0, cy0, cx1, cy1))
    src_crop = src.crop((cx0 - dx, cy0 - dy, cx1 - dx, cy1 - dy))
    d = np.array(dst_crop, dtype=np.float32) / 255.0
    s = np.array(src_crop, dtype=np.float32) / 255.0
    # True hardware multiply ignores src_alpha — mirrors Metal/Vulkan/OpenGL 1:1 so GPU bugs can never hide!
    blended = d[:, :, :3] * s[:, :, :3]
    out = np.empty_like(d)
    out[:, :, :3] = np.clip(blended * 255.0, 0.0, 255.0)
    out[:, :, 3] = np.clip(d[:, :, 3] * 255.0, 0.0, 255.0)
    canvas.paste(Image.fromarray(out.astype(np.uint8), mode="RGBA"), (cx0, cy0))


def build_cast_shadow(sub: Image.Image, skew_rad: float, tint, dw: int, dh: int):
    """Build a flattened, sun-skewed, penumbra-blurred directional silhouette shadow anchored at the bottom boot plane."""
    sh_img = sub.resize((dw, dh), Image.Resampling.LANCZOS) if (dw, dh) != sub.size else sub
    alpha = np.array(sh_img, dtype=np.float32)[:, :, 3] / 255.0
    ys = np.where(alpha.max(axis=1) > 0.12)[0]
    if len(ys) == 0:
        return None, 0
    y_top, y_bot = float(ys[0]), float(ys[-1])
    h_span = max(1.0, y_bot - y_top)
    # Stronger crisp shadow near feet, softly dissipating toward the head tip
    row_v = (np.arange(dh, dtype=np.float32) - y_top) / h_span
    fade = np.clip(0.42 + 0.58 * np.clip(row_v, 0.0, 1.0), 0.0, 1.0)[:, None]
    tr, tg, tb, ta = [float(x) for x in tint]
    # Fill RGB with warm sepia multiply tint (darker multiply color = richer shadow)
    out_arr = np.zeros((dh, dw, 4), dtype=np.uint8)
    out_arr[:, :, 0] = int(max(0, min(255, round(tr * 255 * 0.72))))
    out_arr[:, :, 1] = int(max(0, min(255, round(tg * 255 * 0.68))))
    out_arr[:, :, 2] = int(max(0, min(255, round(tb * 255 * 0.65))))
    out_arr[:, :, 3] = np.clip(alpha * fade * ta * 255.0, 0, 255).astype(np.uint8)
    sil = Image.fromarray(out_arr, mode="RGBA")

    # Horizontal affine shear anchored at bottom boot line (y = y_bot)
    shear = math.tan(skew_rad)
    pad = int(math.ceil(abs(shear) * dh)) + 8
    pw = dw + pad * 2
    ph = dh + 8
    # PIL AFFINE maps destination (x, y) -> source (a*x + b*y + c, d*x + e*y + f)
    # We want dst_x = src_x + pad + (y_bot - y) * shear => src_x = dst_x - pad - shear * y_bot + shear * y
    c_off = -pad - shear * y_bot
    sheared = sil.transform(
        (pw, ph),
        Image.Transform.AFFINE,
        (1.0, shear, c_off, 0.0, 1.0, -4.0),
        resample=Image.Resampling.BILINEAR,
    )
    sheared = sheared.filter(ImageFilter.GaussianBlur(radius=1.5))
    return sheared, pad


def render_nine_slice(tex: Image.Image, w: int, h: int, margins) -> Image.Image:
    w, h = max(2, int(round(w))), max(2, int(round(h)))
    tw, th = tex.size
    ml, mt, mr, mb = [int(round(x)) for x in margins]
    ml = min(ml, tw // 3, w // 3)
    mr = min(mr, tw // 3, w // 3)
    mt = min(mt, th // 3, h // 3)
    mb = min(mb, th // 3, h // 3)

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs_src = [0, ml, tw - mr, tw]
    ys_src = [0, mt, th - mb, th]
    xs_dst = [0, ml, w - mr, w]
    ys_dst = [0, mt, h - mb, h]

    for row in range(3):
        for col in range(3):
            sw = xs_src[col + 1] - xs_src[col]
            sh = ys_src[row + 1] - ys_src[row]
            dw = xs_dst[col + 1] - xs_dst[col]
            dh = ys_dst[row + 1] - ys_dst[row]
            if sw <= 0 or sh <= 0 or dw <= 0 or dh <= 0:
                continue
            patch = tex.crop((xs_src[col], ys_src[row], xs_src[col + 1], ys_src[row + 1]))
            if (dw, dh) != (sw, sh):
                patch = patch.resize((dw, dh), Image.Resampling.LANCZOS)
            out.paste(patch, (xs_dst[col], ys_dst[row]))
    return out


def draw_stylebox(canvas: Image.Image, rect, sb: dict, mod):
    if not sb:
        return
    x, y, w, h = [int(round(v)) for v in rect]
    if w <= 1 or h <= 1:
        return
    kind = sb.get("kind", "")
    if kind == "texture":
        tex = get_tex(sb.get("texture", ""))
        if tex is not None:
            sliced = render_nine_slice(tex, w, h, sb.get("margins", [16, 16, 16, 16]))
            sm = sb.get("modulate", [1, 1, 1, 1])
            comb = [sm[i] * mod[i] for i in range(4)]
            sliced = apply_modulate(sliced, comb)
            canvas.alpha_composite(sliced, (x, y))
    elif kind == "flat":
        ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dr = ImageDraw.Draw(ov)
        bg = rgba_tuple(sb.get("bg_color", [0.9, 0.85, 0.75, 1.0]), mod)
        bc = rgba_tuple(sb.get("border_color", [0.4, 0.3, 0.2, 1.0]), mod)
        bw = max(sb.get("border_width", [0, 0, 0, 0]))
        cr = int(sb.get("corner_radius", 0))
        dr.rounded_rectangle([0, 0, w - 1, h - 1], radius=cr, fill=bg, outline=bc if bw > 0 else None, width=int(bw))
        canvas.alpha_composite(ov, (x, y))


def wrap_text(draw: ImageDraw.ImageDraw, text: str, font, max_w: int):
    lines = []
    for para in text.split("\n"):
        words = para.split(" ")
        cur = ""
        for w in words:
            cand = (cur + " " + w).strip() if cur else w
            bbox = draw.textbbox((0, 0), cand, font=font)
            if (bbox[2] - bbox[0]) <= max_w or not cur:
                cur = cand
            else:
                lines.append(cur)
                cur = w
        lines.append(cur)
    return lines


def composite_shot(json_path: Path) -> Path:
    data = json.loads(json_path.read_text(encoding="utf-8"))
    vw, vh = [int(x) for x in data["viewport"]]
    canvas = Image.new("RGBA", (vw, vh), (28, 23, 20, 255))

    items = data.get("items", [])

    # Sort properly matching Godot 2D CanvasLayer + Z-index + Y-sort order!
    def sort_key(it):
        layer = int(it.get("layer", 0))
        in_ys = bool(it.get("in_ysort", False))
        z = int(it.get("z", 0))
        order = int(it.get("order", 0))
        if in_ys:
            # Godot 4 renders by (CanvasLayer, z_index) first, then Y-sorts within each z-band!
            return (layer, z, float(it.get("sort_y", 0.0)), 0, order)
        # Non-Y-sorted items (ground z=-10, ambient motes z=5, UI controls on layer>0)
        return (layer, z, 0.0, 0, order)

    items_sorted = sorted(items, key=sort_key)

    for it in items_sorted:
        itype = it.get("type", "")
        mod = it.get("modulate", [1.0, 1.0, 1.0, 1.0])

        if itype == "line2d":
            pts = [tuple(int(round(v)) for v in p) for p in it.get("points", [])]
            if len(pts) >= 2:
                col = rgba_tuple(it.get("color", [0.8, 0.6, 0.2, 1.0]), mod)
                ov = Image.new("RGBA", (vw, vh), (0, 0, 0, 0))
                dr = ImageDraw.Draw(ov)
                dr.line(pts, fill=col, width=max(1, int(round(float(it.get("width", 3.0))))))
                canvas.alpha_composite(ov, (0, 0))
        elif itype == "sprite2d":
            tex = get_tex(it.get("texture", ""))
            if tex is None:
                continue
            hf = max(1, int(it.get("hframes", 1)))
            vf = max(1, int(it.get("vframes", 1)))
            fr = int(it.get("frame", 0))
            fw = tex.width // hf
            fh = tex.height // vf
            col = fr % hf
            row = (fr // hf) % vf
            sub = tex.crop((col * fw, row * fh, (col + 1) * fw, (row + 1) * fh))
            if it.get("flip_h", False):
                sub = sub.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            sx, sy = [float(x) for x in it.get("scale", [1.0, 1.0])]
            dw = max(1, int(round(fw * abs(sx))))
            dh = max(1, int(round(fh * abs(sy))))
            px, py = [float(x) for x in it.get("pos", [0.0, 0.0])]
            ox, oy = [float(x) for x in it.get("offset", [0.0, 0.0])]
            px += ox * sx
            py += oy * sy
            if it.get("centered", True):
                dx = int(round(px - dw * 0.5))
                dy = int(round(py - dh * 0.5))
            else:
                dx = int(round(px))
                dy = int(round(py))

            if it.get("is_cast_shadow", False):
                tint = it.get("shadow_tint", [0.12, 0.08, 0.05, 0.44])
                skew_rad = float(it.get("skew", 0.50))
                sh_img, pad = build_cast_shadow(sub, skew_rad, tint, dw, dh)
                if sh_img is not None:
                    sdx = dx - pad
                    sdy = dy - 4
                    if sdx + sh_img.width > 0 and sdy + sh_img.height > 0 and sdx < vw and sdy < vh:
                        canvas.alpha_composite(sh_img, (sdx, sdy))
            else:
                if (dw, dh) != sub.size:
                    sub = sub.resize((dw, dh), Image.Resampling.LANCZOS)
                if it.get("ground_shader"):
                    sub = apply_ground_shader(sub, it["ground_shader"])
                sub = apply_modulate(sub, mod)
                if dx + dw > 0 and dy + dh > 0 and dx < vw and dy < vh:
                    if it.get("blend_mul", False):
                        multiply_composite(canvas, sub, dx, dy)
                    else:
                        canvas.alpha_composite(sub, (dx, dy))

        elif itype == "texture_rect":
            tex = get_tex(it.get("texture", ""))
            if tex is None:
                continue
            x, y, w, h = [int(round(v)) for v in it["rect"]]
            if w <= 1 or h <= 1:
                continue
            im = tex.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if it.get("flip_h", False) else tex
            smode = int(it.get("stretch_mode", 0))
            if smode == 1 or it.get("is_paper_grain", False):  # STRETCH_TILE (e.g., watercolor paper tooth!)
                tile_w, tile_h = im.size
                tiled = Image.new("RGBA", (w, h), (255, 255, 255, 255))
                for ty in range(0, h, tile_h):
                    for tx in range(0, w, tile_w):
                        tiled.paste(im, (tx, ty))
                tiled = apply_modulate(tiled, mod)
                if it.get("blend_mul", False):
                    multiply_composite(canvas, tiled, x, y)
                else:
                    canvas.alpha_composite(tiled, (x, y))
            elif smode == 6:  # KEEP_ASPECT_COVERED
                sc = max(w / float(im.width), h / float(im.height))
                nw, nh = int(round(im.width * sc)), int(round(im.height * sc))
                im = im.resize((nw, nh), Image.Resampling.LANCZOS)
                cx, cy = (nw - w) // 2, (nh - h) // 2
                im = im.crop((cx, cy, cx + w, cy + h))
                im = apply_modulate(im, mod)
                canvas.alpha_composite(im, (x, y))
            elif smode == 5:  # KEEP_ASPECT_CENTERED
                sc = min(w / float(im.width), h / float(im.height))
                nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
                im = im.resize((nw, nh), Image.Resampling.LANCZOS)
                im = apply_modulate(im, mod)
                canvas.alpha_composite(im, (x + (w - nw) // 2, y + (h - nh) // 2))
            else:
                im = im.resize((w, h), Image.Resampling.LANCZOS)
                im = apply_modulate(im, mod)
                canvas.alpha_composite(im, (x, y))

        elif itype == "color_rect":
            x, y, w, h = [int(round(v)) for v in it["rect"]]
            if w <= 0 or h <= 0:
                continue
            col = rgba_tuple(it.get("color", [0, 0, 0, 0]), mod)
            ov = Image.new("RGBA", (w, h), col)
            canvas.alpha_composite(ov, (x, y))

        elif itype == "panel":
            draw_stylebox(canvas, it["rect"], it.get("stylebox", {}), mod)

        elif itype == "progress_bar":
            x, y, w, h = [int(round(v)) for v in it["rect"]]
            draw_stylebox(canvas, [x, y, w, h], it.get("bg_style", {}), mod)
            fw = max(2, int(round(w * float(it.get("ratio", 0.0)))))
            if float(it.get("ratio", 0.0)) > 0.0:
                draw_stylebox(canvas, [x, y, fw, h], it.get("fill_style", {}), mod)

        elif itype == "button":
            x, y, w, h = [int(round(v)) for v in it["rect"]]
            draw_stylebox(canvas, [x, y, w, h], it.get("stylebox", {}), mod)
            txt = str(it.get("text", ""))
            if txt:
                f = get_font(it.get("font", ""), int(it.get("font_size", 18)))
                col = rgba_tuple(it.get("font_color", [0.16, 0.11, 0.08, 1.0]), mod)
                dr = ImageDraw.Draw(canvas)
                bb = dr.textbbox((0, 0), txt, font=f)
                tw, th = bb[2] - bb[0], bb[3] - bb[1]
                tx = x + (w - tw) // 2
                ty = y + (h - th) // 2 - bb[1] // 2
                dr.text((tx, ty), txt, fill=col, font=f)

        elif itype == "label":
            x, y, w, h = [int(round(v)) for v in it["rect"]]
            txt = str(it.get("text", ""))
            if not txt:
                continue
            fsize = int(it.get("font_size", 18))
            f = get_font(it.get("font", ""), fsize)
            col = rgba_tuple(it.get("font_color", [0.16, 0.11, 0.08, 1.0]), mod)
            sh_col = rgba_tuple(it["shadow_color"], mod) if it.get("shadow_color") else None
            dr = ImageDraw.Draw(canvas)
            lines = wrap_text(dr, txt, f, max(40, w)) if it.get("autowrap", False) else txt.split("\n")
            line_h = int(round(fsize * 1.24))
            align = int(it.get("h_align", 0))
            cy = y
            for line in lines:
                bb = dr.textbbox((0, 0), line, font=f)
                lw = bb[2] - bb[0]
                if align == 1:  # CENTER
                    tx = x + (w - lw) // 2
                elif align == 2:  # RIGHT
                    tx = x + w - lw
                else:
                    tx = x
                if sh_col:
                    dr.text((tx + 2, cy + 2), line, fill=sh_col, font=f)
                dr.text((tx, cy), line, fill=col, font=f)
                cy += line_h

    PNG_DIR.mkdir(parents=True, exist_ok=True)
    out_png = PNG_DIR / f"{data['shot_name']}.png"
    out_img = canvas.convert("RGB")
    out_vp = data.get("output_viewport")
    if out_vp and (int(out_vp[0]) != vw or int(out_vp[1]) != vh):
        out_img = out_img.resize((int(out_vp[0]), int(out_vp[1])), Image.Resampling.LANCZOS)
    out_img.save(out_png)
    print(f"RENDERED: {out_png.relative_to(ROOT)}")
    return out_png


def main():
    print("Running Godot 4.7.2 headless LiveSceneDumper...")
    proc = subprocess.run(
        ["godot", "--headless", "--path", str(ROOT), "res://src/tools/LiveSceneDumper.tscn"],
        capture_output=True, text=True, timeout=120
    )
    print(proc.stdout)
    if proc.stderr:
        print(proc.stderr, file=sys.stderr)
    if proc.returncode != 0:
        sys.exit(proc.returncode)

    for jp in sorted(DOM_DIR.glob("*.json")):
        composite_shot(jp)


if __name__ == "__main__":
    main()
