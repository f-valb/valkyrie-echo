#!/usr/bin/env python3
"""
Valkyrie Echo — AI-Generated HD-2D Asset Processor
1. Smart border flood-fill background removal (handles white, black, or existing alpha)
2. Slices 3-view character turnaround sheets into 8-dir x 4-frame HD spritesheets (256x256/cell)
3. Converts monster illustrations into 4x2 animated spritesheets (256x256, 384x384 for MVP)
4. Generates volumetric Sobel normal maps for every sprite, prop, and PBR ground texture
"""

import os
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "assets", "raw_gen")
TEX_DIR = os.path.join(ROOT, "assets", "textures")
SPR_PLAYER = os.path.join(ROOT, "assets", "sprites", "player")
SPR_NPC = os.path.join(ROOT, "assets", "sprites", "npcs")
SPR_MON = os.path.join(ROOT, "assets", "sprites", "monsters")
PROP_DIR = os.path.join(ROOT, "assets", "props")
os.makedirs(PROP_DIR, exist_ok=True)


def remove_background(img: Image.Image, tol: float = 42.0) -> Image.Image:
    """Border flood-fill background removal supporting white, black, or already-alpha images."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape

    # If corners are already transparent, trust existing alpha
    corners = [arr[2, 2], arr[2, w - 3], arr[h - 3, 2], arr[h - 3, w - 3]]
    if sum(1 for c in corners if c[3] < 20) >= 3:
        return rgba

    # Estimate background RGB from corners
    bg_rgb = np.median(np.array([c[:3] for c in corners], dtype=np.float32), axis=0)
    rgb = arr[..., :3].astype(np.float32)
    dist = np.sqrt(np.sum((rgb - bg_rgb[None, None, :]) ** 2, axis=-1))

    # Fast border BFS flood-fill on downsampled-safe exact pixel grid
    bg_mask = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if dist[0, x] < tol:
            bg_mask[0, x] = True
            q.append((0, x))
        if dist[h - 1, x] < tol:
            bg_mask[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if dist[y, 0] < tol and not bg_mask[y, 0]:
            bg_mask[y, 0] = True
            q.append((y, 0))
        if dist[y, w - 1] < tol and not bg_mask[y, w - 1]:
            bg_mask[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg_mask[ny, nx] and dist[ny, nx] < tol:
                bg_mask[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(bg_mask, 0, 255).astype(np.uint8)
    # Softly remove 1px halo near background
    dilated = np.asarray(Image.fromarray(bg_mask.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(3))) > 0
    edge = dilated & (~bg_mask) & (dist < tol * 1.9)
    alpha = np.where(edge, np.clip((dist - tol * 0.7) / (tol * 1.2) * 255.0, 0, 255).astype(np.uint8), alpha)

    out = arr.copy()
    out[..., 3] = alpha
    return Image.fromarray(out, mode="RGBA")


def crop_to_alpha(img: Image.Image, pad: int = 8) -> Image.Image:
    bbox = img.getbbox()
    if bbox is None:
        return img
    x0, y0, x1, y1 = bbox
    x0 = max(0, x0 - pad)
    y0 = max(0, y0 - pad)
    x1 = min(img.width, x1 + pad)
    y1 = min(img.height, y1 + pad)
    return img.crop((x0, y0, x1, y1))


def fit_bottom_center(img: Image.Image, cell: int, fill_ratio: float = 0.88) -> Image.Image:
    cropped = crop_to_alpha(img, pad=4)
    cw, ch = cropped.size
    scale = min((cell * fill_ratio) / max(cw, 1), (cell * fill_ratio) / max(ch, 1))
    nw, nh = max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    px = (cell - nw) // 2
    py = cell - nh - int(cell * 0.04)
    canvas.paste(resized, (px, max(0, py)), resized)
    return canvas


def make_anim_variant(base: Image.Image, dy: int = 0, sx: float = 1.0, sy: float = 1.0, rot: float = 0.0, dx: int = 0) -> Image.Image:
    cell = base.width
    nw = max(1, int(round(cell * sx)))
    nh = max(1, int(round(cell * sy)))
    im = base.resize((nw, nh), Image.Resampling.LANCZOS)
    if abs(rot) > 0.1:
        im = im.rotate(rot, resample=Image.Resampling.BICUBIC, expand=False)
    out = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    px = (cell - nw) // 2 + dx
    py = cell - nh + dy
    out.paste(im, (px, py), im)
    return out


def sprite_to_normal_map(img: Image.Image, strength: float = 2.8) -> Image.Image:
    arr = np.asarray(img, dtype=np.float32) / 255.0
    alpha = arr[..., 3]
    luma = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
    pillow = np.asarray(Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=7)), dtype=np.float32) / 255.0
    detail = np.asarray(Image.fromarray((luma * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=1)), dtype=np.float32) / 255.0
    height = (pillow * 0.7 + detail * 0.3) * (alpha > 0.05)
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    dz = np.ones_like(height) * 0.78
    length = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    normal = np.stack([(-dx / length) * 0.5 + 0.5, (-dy / length) * 0.5 + 0.5, (dz / length) * 0.5 + 0.5], axis=-1)
    neutral = np.array([0.5, 0.5, 1.0], dtype=np.float32)
    out = np.where((alpha > 0.05)[..., None], normal, neutral)
    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def slice_turnaround(img: Image.Image) -> list[Image.Image]:
    """Split a 3-figure turnaround sheet into [Front, Back, Left] using vertical column density."""
    arr = np.asarray(img, dtype=np.uint8)
    col_has = np.sum(arr[..., 3] > 25, axis=0) > 12
    spans = []
    in_span = False
    start = 0
    for x, val in enumerate(col_has):
        if val and not in_span:
            in_span = True
            start = x
        elif not val and in_span:
            if x - start > 60:
                spans.append((start, x))
            in_span = False
    if in_span and len(col_has) - start > 60:
        spans.append((start, len(col_has)))

    if len(spans) >= 3:
        # Take the 3 widest figures in left-to-right order
        spans = sorted(sorted(spans, key=lambda s: s[1] - s[0], reverse=True)[:3], key=lambda s: s[0])
        return [img.crop((x0, 0, x1, img.height)) for x0, x1 in spans]
    # Fallback even thirds
    tw = img.width // 3
    return [img.crop((i * tw, 0, (i + 1) * tw, img.height)) for i in range(3)]


def process_turnaround(raw_name: str, out_dir: str, out_name: str, cell: int = 256):
    path = os.path.join(RAW_DIR, raw_name)
    if not os.path.exists(path):
        print(f"SKIP missing {path}")
        return
    clean = remove_background(Image.open(path), tol=44.0)
    views = slice_turnaround(clean)
    v_front = fit_bottom_center(views[0], cell, 0.90)
    v_back = fit_bottom_center(views[1], cell, 0.90)
    v_left = fit_bottom_center(views[2], cell, 0.90)
    v_right = v_left.transpose(Image.FLIP_LEFT_RIGHT)

    # 8 RO directions: S, SW, W, NW, N, NE, E, SE
    dir_views = [v_front, v_left, v_left, v_back, v_back, v_right, v_right, v_front]
    sheet = Image.new("RGBA", (cell * 4, cell * 8), (0, 0, 0, 0))
    for r, base in enumerate(dir_views):
        f0 = base
        f1 = make_anim_variant(base, dy=-10, sx=0.98, sy=1.03, rot=-2.5)
        f2 = make_anim_variant(base, dy=-8, sx=1.02, sy=0.98, rot=2.5)
        f3 = make_anim_variant(base, dy=-14, sx=1.06, sy=1.04, rot=-5.0, dx=8)
        for c, fr in enumerate((f0, f1, f2, f3)):
            sheet.paste(fr, (c * cell, r * cell), fr)

    out_path = os.path.join(out_dir, f"{out_name}.png")
    sheet.save(out_path)
    sprite_to_normal_map(sheet, strength=2.6).save(os.path.join(out_dir, f"{out_name}_normal.png"))
    print(f"Processed turnaround -> {out_name} ({sheet.size})")


def process_monster(raw_name: str, out_name: str, cell: int = 256):
    path = os.path.join(RAW_DIR, raw_name)
    if not os.path.exists(path):
        print(f"SKIP missing {path}")
        return
    clean = remove_background(Image.open(path), tol=42.0)
    base = fit_bottom_center(clean, cell, 0.88)

    sheet = Image.new("RGBA", (cell * 4, cell * 2), (0, 0, 0, 0))
    # Row 0: Idle / Move squash-and-stretch bounce
    row0 = [
        base,
        make_anim_variant(base, dy=-12, sx=0.95, sy=1.06, rot=-2.0),
        make_anim_variant(base, dy=0, sx=1.05, sy=0.95, rot=1.5),
        make_anim_variant(base, dy=-8, sx=0.97, sy=1.03, rot=2.0),
    ]
    # Row 1: Attack windup + lunge
    row1 = [
        make_anim_variant(base, dy=-6, sx=1.06, sy=0.94, rot=5.0),
        make_anim_variant(base, dy=-18, sx=1.08, sy=1.08, rot=-7.0, dx=-10),
        make_anim_variant(base, dy=-4, sx=1.03, sy=0.97, rot=-3.0),
        base,
    ]
    for c, fr in enumerate(row0):
        sheet.paste(fr, (c * cell, 0), fr)
    for c, fr in enumerate(row1):
        sheet.paste(fr, (c * cell, cell), fr)

    sheet.save(os.path.join(SPR_MON, f"{out_name}.png"))
    sprite_to_normal_map(sheet, strength=2.8).save(os.path.join(SPR_MON, f"{out_name}_normal.png"))
    print(f"Processed monster -> {out_name} ({sheet.size})")


def process_ground_texture(raw_name: str, tex_name: str, size: int = 512):
    path = os.path.join(RAW_DIR, raw_name)
    if not os.path.exists(path):
        print(f"SKIP missing {path}")
        return
    img = Image.open(path).convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    img.save(os.path.join(TEX_DIR, f"{tex_name}_albedo.png"))

    arr = np.asarray(img, dtype=np.float32) / 255.0
    luma = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
    # Compute tileable Sobel normal map
    strength = 2.8 if tex_name in ("cobble", "crypt_stone") else 1.8
    dx = (np.roll(luma, -1, axis=1) - np.roll(luma, 1, axis=1)) * strength
    dy = (np.roll(luma, -1, axis=0) - np.roll(luma, 1, axis=0)) * strength
    dz = np.ones_like(luma)
    length = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    nrgb = np.stack([(-dx / length) * 0.5 + 0.5, (-dy / length) * 0.5 + 0.5, (dz / length) * 0.5 + 0.5], axis=-1)
    Image.fromarray(np.clip(nrgb * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(TEX_DIR, f"{tex_name}_normal.png"))
    rough = np.clip(0.84 - luma * 0.22, 0.35, 0.96)
    Image.fromarray((rough * 255).astype(np.uint8), mode="L").save(os.path.join(TEX_DIR, f"{tex_name}_roughness.png"))
    print(f"Processed PBR texture -> {tex_name}")


def process_prop(raw_name: str, prop_name: str, size: int = 512):
    path = os.path.join(RAW_DIR, raw_name)
    if not os.path.exists(path):
        print(f"SKIP missing {path}")
        return
    clean = remove_background(Image.open(path), tol=36.0)
    fitted = fit_bottom_center(clean, size, 0.94)
    fitted.save(os.path.join(PROP_DIR, f"{prop_name}.png"))
    sprite_to_normal_map(fitted, strength=2.4).save(os.path.join(PROP_DIR, f"{prop_name}_normal.png"))
    print(f"Processed 2.5D prop -> {prop_name}")


if __name__ == "__main__":
    for p in ("novice", "swordsman", "mage", "archer"):
        process_turnaround(f"player_{p}.png", SPR_PLAYER, p, 256)
    for n in ("kafra", "blacksmith", "merchant", "job_master"):
        process_turnaround(f"npc_{n}.png", SPR_NPC, n, 256)
    for m in ("poring", "drops", "lunatic", "hornet", "wolf", "willow", "spore", "skeleton", "gargoyle"):
        process_monster(f"mon_{m}.png", m, 256)
    process_monster("mon_dark_lord_mvp.png", "dark_lord_mvp", 384)
    for t in ("cobble", "grass", "dirt", "forest_floor", "crypt_stone", "roof_tile", "stucco_wall", "wood_planks"):
        process_ground_texture(f"tex_{t}.png", t, 512)
    for pr in ("house", "fountain", "tree_meadow", "tree_woods"):
        process_prop(f"prop_{pr}.png", pr, 512)
    print("All AI-generated HD-2D assets processed cleanly!")
