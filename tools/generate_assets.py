#!/usr/bin/env python3
"""
Valkyrie Echo — High-Quality HD-2D Asset & Normal-Map Generator
Generates:
  1. Seamless 512x512 PBR terrain & architecture textures (albedo + normal + roughness)
  2. 4x supersampled 128x128 8-direction x 4-frame normal-mapped character & NPC spritesheets
  3. 4x supersampled monster spritesheets (+ towering 256x256 MVP Boss) with normal maps
  4. Arcane magic circle & crisp 48x48 RPG UI icons
"""

import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures")
SPR_PLAYER = os.path.join(ROOT, "assets", "sprites", "player")
SPR_MON = os.path.join(ROOT, "assets", "sprites", "monsters")
SPR_NPC = os.path.join(ROOT, "assets", "sprites", "npcs")
ICON_DIR = os.path.join(ROOT, "assets", "icons")

for d in (TEX_DIR, SPR_PLAYER, SPR_MON, SPR_NPC, ICON_DIR):
    os.makedirs(d, exist_ok=True)


# ---------------------------------------------------------------------------
# Noise & Normal Map Utilities
# ---------------------------------------------------------------------------
def tileable_value_noise(size: int, grid: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    base = rng.random((grid, grid), dtype=np.float32)
    ys = np.linspace(0, grid, size, endpoint=False)
    xs = np.linspace(0, grid, size, endpoint=False)
    yi = np.floor(ys).astype(int)
    xi = np.floor(xs).astype(int)
    yf = ys - yi
    xf = xs - xi
    # Smoothstep
    u = xf * xf * (3.0 - 2.0 * xf)
    v = yf * yf * (3.0 - 2.0 * yf)

    x0 = xi % grid
    x1 = (xi + 1) % grid
    y0 = yi % grid
    y1 = (yi + 1) % grid

    c00 = base[np.ix_(y0, x0)]
    c10 = base[np.ix_(y0, x1)]
    c01 = base[np.ix_(y1, x0)]
    c11 = base[np.ix_(y1, x1)]

    top = c00 * (1.0 - u[None, :]) + c10 * u[None, :]
    bot = c01 * (1.0 - u[None, :]) + c11 * u[None, :]
    return top * (1.0 - v[:, None]) + bot * v[:, None]


def fbm_tileable(size: int, octaves=((8, 0.5), (16, 0.25), (32, 0.15), (64, 0.1)), seed=42) -> np.ndarray:
    acc = np.zeros((size, size), dtype=np.float32)
    total = 0.0
    for i, (g, w) in enumerate(octaves):
        acc += tileable_value_noise(size, g, seed + i * 97) * w
        total += w
    return acc / max(total, 1e-6)


def height_to_normal(height: np.ndarray, strength: float = 2.5) -> Image.Image:
    # Periodic Sobel gradient for seamless tileable normal maps
    dx = (
        np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    ) * strength
    dy = (
        np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    ) * strength
    dz = np.ones_like(height)
    length = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    nx = (-dx / length) * 0.5 + 0.5
    ny = (-dy / length) * 0.5 + 0.5
    nz = (dz / length) * 0.5 + 0.5
    rgb = np.stack([nx, ny, nz], axis=-1)
    return Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def sprite_to_normal_map(img: Image.Image, strength: float = 3.0) -> Image.Image:
    """Compute a smooth volumetric + detail normal map for a 2D RGBA sprite."""
    arr = np.asarray(img, dtype=np.float32) / 255.0
    alpha = arr[..., 3]
    luma = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]

    # Distance-like soft pillow from blurred alpha for rounded 3D volume
    alpha_img = Image.fromarray((alpha * 255).astype(np.uint8), mode="L")
    pillow = np.asarray(alpha_img.filter(ImageFilter.GaussianBlur(radius=6)), dtype=np.float32) / 255.0
    detail = np.asarray(
        Image.fromarray((luma * 255).astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(radius=1)),
        dtype=np.float32,
    ) / 255.0

    height = (pillow * 0.72 + detail * 0.28) * (alpha > 0.05)
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    dz = np.ones_like(height) * 0.75
    length = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    nx = (-dx / length) * 0.5 + 0.5
    ny = (-dy / length) * 0.5 + 0.5
    nz = (dz / length) * 0.5 + 0.5

    # Neutral normal outside sprite
    mask = (alpha > 0.05)[..., None]
    normal = np.stack([nx, ny, nz], axis=-1)
    neutral = np.array([0.5, 0.5, 1.0], dtype=np.float32)
    out = np.where(mask, normal, neutral)
    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def save_pbr_set(name: str, albedo: Image.Image, height: np.ndarray, normal_strength=2.5, rough_base=0.78, rough_var=0.18):
    albedo.save(os.path.join(TEX_DIR, f"{name}_albedo.png"))
    normal = height_to_normal(height, strength=normal_strength)
    normal.save(os.path.join(TEX_DIR, f"{name}_normal.png"))
    rough = np.clip(rough_base + (0.5 - height) * rough_var, 0.15, 0.98)
    Image.fromarray((rough * 255).astype(np.uint8), mode="L").save(os.path.join(TEX_DIR, f"{name}_roughness.png"))


# ---------------------------------------------------------------------------
# 1. PBR Terrain & Architecture Textures
# ---------------------------------------------------------------------------
def generate_pbr_textures():
    S = 512

    # Grass (sunlit lush Prontera meadow)
    n1 = fbm_tileable(S, ((8, 0.45), (16, 0.3), (32, 0.15), (64, 0.1)), seed=11)
    blades = tileable_value_noise(S, 128, seed=19)
    h = np.clip(n1 * 0.7 + blades * 0.3, 0, 1)
    r = np.clip(0.24 + n1 * 0.22 + blades * 0.06, 0, 1)
    g = np.clip(0.46 + n1 * 0.24 + blades * 0.08, 0, 1)
    b = np.clip(0.16 + n1 * 0.10, 0, 1)
    grass_img = Image.fromarray((np.stack([r, g, b], axis=-1) * 255).astype(np.uint8))
    # Add tiny painted grass strokes & wildflowers
    draw = ImageDraw.Draw(grass_img)
    rng = random.Random(101)
    for _ in range(900):
        x, y = rng.randrange(S), rng.randrange(S)
        c = rng.choice([(74, 138, 48), (112, 174, 68), (58, 112, 38), (134, 192, 82)])
        draw.line((x, y, x + rng.randint(-3, 3), y - rng.randint(4, 9)), fill=c, width=1)
    for _ in range(36):
        x, y = rng.randrange(S), rng.randrange(S)
        fc = rng.choice([(255, 240, 150), (255, 210, 225), (245, 248, 255)])
        draw.ellipse((x - 2, y - 2, x + 2, y + 2), fill=fc)
    save_pbr_set("grass", grass_img, h, normal_strength=2.2, rough_base=0.86)

    # Cobblestone (warm sunlit Prontera limestone plaza)
    cob_h = np.zeros((S, S), dtype=np.float32)
    cob_rgb = np.zeros((S, S, 3), dtype=np.float32)
    noise = fbm_tileable(S, ((16, 0.5), (32, 0.3), (64, 0.2)), seed=23)
    rows, cols = 8, 8
    cell_h, cell_w = S // rows, S // cols
    rng = random.Random(202)
    # Base mortar
    cob_rgb[..., 0] = 0.34 + noise * 0.08
    cob_rgb[..., 1] = 0.33 + noise * 0.08
    cob_rgb[..., 2] = 0.28 + noise * 0.06
    cob_h[:, :] = 0.15 + noise * 0.1
    yy, xx = np.mgrid[0:S, 0:S]
    for ry in range(rows):
        offset_x = (cell_w // 2) if (ry % 2 == 1) else 0
        for cx in range(cols):
            x0 = (cx * cell_w + offset_x) % S
            y0 = ry * cell_h
            # Distance inside stone
            dx = ((xx - x0) % S).astype(np.float32)
            dy = ((yy - y0) % S).astype(np.float32)
            # Local normalized coords [0, 1] inside cell
            u = dx / cell_w
            v = dy / cell_h
            inside = (u >= 0.06) & (u <= 0.94) & (v >= 0.08) & (v <= 0.92)
            edge_u = np.minimum(u - 0.06, 0.94 - u) / 0.44
            edge_v = np.minimum(v - 0.08, 0.92 - v) / 0.42
            bevel = np.clip(np.minimum(edge_u, edge_v) * 4.0, 0.0, 1.0)
            tone = rng.uniform(-0.07, 0.08)
            warm = rng.uniform(-0.03, 0.04)
            stone_h = 0.55 + 0.35 * bevel + noise * 0.1
            sr = np.clip(0.74 + tone + warm + (noise - 0.5) * 0.12, 0, 1)
            sg = np.clip(0.70 + tone + (noise - 0.5) * 0.12, 0, 1)
            sb = np.clip(0.61 + tone - warm + (noise - 0.5) * 0.10, 0, 1)
            cob_h = np.where(inside, stone_h, cob_h)
            cob_rgb[..., 0] = np.where(inside, sr, cob_rgb[..., 0])
            cob_rgb[..., 1] = np.where(inside, sg, cob_rgb[..., 1])
            cob_rgb[..., 2] = np.where(inside, sb, cob_rgb[..., 2])
    cob_img = Image.fromarray((np.clip(cob_rgb, 0, 1) * 255).astype(np.uint8))
    save_pbr_set("cobble", cob_img, cob_h, normal_strength=4.5, rough_base=0.68, rough_var=0.25)

    # Dirt path
    dn = fbm_tileable(S, ((8, 0.4), (16, 0.3), (32, 0.2), (64, 0.1)), seed=31)
    pebbles = tileable_value_noise(S, 64, seed=37)
    dh = np.clip(dn * 0.75 + pebbles * 0.25, 0, 1)
    dr = np.clip(0.56 + dn * 0.18 + (pebbles - 0.5) * 0.08, 0, 1)
    dg = np.clip(0.44 + dn * 0.15 + (pebbles - 0.5) * 0.07, 0, 1)
    db = np.clip(0.28 + dn * 0.10 + (pebbles - 0.5) * 0.05, 0, 1)
    save_pbr_set("dirt", Image.fromarray((np.stack([dr, dg, db], axis=-1) * 255).astype(np.uint8)), dh, 2.5, 0.90)

    # Forest floor (mossy dappled woodland)
    fn = fbm_tileable(S, ((8, 0.4), (16, 0.3), (32, 0.2), (64, 0.1)), seed=43)
    fh = fn
    fr = np.clip(0.18 + fn * 0.18, 0, 1)
    fg = np.clip(0.32 + fn * 0.22, 0, 1)
    fb = np.clip(0.14 + fn * 0.10, 0, 1)
    f_img = Image.fromarray((np.stack([fr, fg, fb], axis=-1) * 255).astype(np.uint8))
    fdraw = ImageDraw.Draw(f_img)
    rng = random.Random(303)
    for _ in range(180):
        x, y = rng.randrange(S), rng.randrange(S)
        lc = rng.choice([(135, 92, 46), (112, 74, 38), (82, 128, 52), (164, 118, 56)])
        fdraw.ellipse((x - 4, y - 2, x + 4, y + 2), fill=lc)
    save_pbr_set("forest_floor", f_img, fh, 2.8, 0.88)

    # Crypt stone (dark weathered carved dungeon slate)
    cn = fbm_tileable(S, ((8, 0.4), (16, 0.3), (32, 0.2), (64, 0.1)), seed=53)
    ch = np.full((S, S), 0.18, dtype=np.float32)
    crgb = np.zeros((S, S, 3), dtype=np.float32)
    crgb[..., 0] = 0.10 + cn * 0.05
    crgb[..., 1] = 0.11 + cn * 0.05
    crgb[..., 2] = 0.15 + cn * 0.06
    tiles = 4
    ts = S // tiles
    rng = random.Random(404)
    for ry in range(tiles):
        ox = (ts // 2) if (ry % 2 == 1) else 0
        for cx in range(tiles):
            x0, y0 = (cx * ts + ox) % S, ry * ts
            u = ((xx - x0) % S).astype(np.float32) / ts
            v = ((yy - y0) % S).astype(np.float32) / ts
            inside = (u >= 0.04) & (u <= 0.96) & (v >= 0.04) & (v <= 0.96)
            edge = np.clip(np.minimum(np.minimum(u - 0.04, 0.96 - u), np.minimum(v - 0.04, 0.96 - v)) * 10.0, 0, 1)
            tone = rng.uniform(-0.04, 0.05)
            sh = 0.55 + 0.35 * edge + cn * 0.15
            ch = np.where(inside, sh, ch)
            crgb[..., 0] = np.where(inside, np.clip(0.24 + tone + cn * 0.10, 0, 1), crgb[..., 0])
            crgb[..., 1] = np.where(inside, np.clip(0.25 + tone + cn * 0.10, 0, 1), crgb[..., 1])
            crgb[..., 2] = np.where(inside, np.clip(0.32 + tone + cn * 0.12, 0, 1), crgb[..., 2])
    save_pbr_set("crypt_stone", Image.fromarray((crgb * 255).astype(np.uint8)), ch, 4.2, 0.62)

    # Stucco wall (medieval town plaster)
    wn = fbm_tileable(S, ((8, 0.5), (16, 0.3), (32, 0.2)), seed=61)
    wr = np.clip(0.84 + (wn - 0.5) * 0.12, 0, 1)
    wg = np.clip(0.79 + (wn - 0.5) * 0.12, 0, 1)
    wb = np.clip(0.69 + (wn - 0.5) * 0.10, 0, 1)
    save_pbr_set("stucco_wall", Image.fromarray((np.stack([wr, wg, wb], axis=-1) * 255).astype(np.uint8)), wn, 1.8, 0.85)

    # Roof tile (iconic Prontera sapphire-cobalt shingles)
    rn = fbm_tileable(S, ((16, 0.5), (32, 0.5)), seed=71)
    rh = np.zeros((S, S), dtype=np.float32)
    rrgb = np.zeros((S, S, 3), dtype=np.float32)
    scols, srows = 8, 8
    sw, sh_px = S // scols, S // srows
    for ry in range(srows):
        ox = (sw // 2) if (ry % 2 == 1) else 0
        for cx in range(scols):
            x0, y0 = (cx * sw + ox) % S, ry * sh_px
            u = ((xx - x0) % S).astype(np.float32) / sw
            v = ((yy - y0) % S).astype(np.float32) / sh_px
            inside = (u >= 0.03) & (u <= 0.97) & (v >= 0.04) & (v <= 0.96)
            slope = np.clip(1.0 - v * 0.6, 0.2, 1.0)
            rh = np.where(inside, slope * 0.8 + rn * 0.2, rh)
            rrgb[..., 0] = np.where(inside, np.clip(0.18 + slope * 0.10 + rn * 0.05, 0, 1), rrgb[..., 0])
            rrgb[..., 1] = np.where(inside, np.clip(0.32 + slope * 0.16 + rn * 0.06, 0, 1), rrgb[..., 1])
            rrgb[..., 2] = np.where(inside, np.clip(0.56 + slope * 0.20 + rn * 0.08, 0, 1), rrgb[..., 2])
    save_pbr_set("roof_tile", Image.fromarray((rrgb * 255).astype(np.uint8)), rh, 3.8, 0.55)

    # Wood planks
    wn_x = tileable_value_noise(S, 8, seed=81)
    wn_y = tileable_value_noise(S, 64, seed=83)
    grain = np.sin((yy / S * 28.0 + wn_x * 4.0) * math.pi) * 0.5 + 0.5
    wh = np.clip(grain * 0.6 + wn_y * 0.4, 0, 1)
    # Plank seams
    seam = ((yy % 64) < 3) | ((yy % 64) > 61)
    wh = np.where(seam, 0.1, wh)
    w_r = np.where(seam, 0.18, np.clip(0.42 + wh * 0.18, 0, 1))
    w_g = np.where(seam, 0.12, np.clip(0.28 + wh * 0.14, 0, 1))
    w_b = np.where(seam, 0.07, np.clip(0.16 + wh * 0.09, 0, 1))
    save_pbr_set("wood_planks", Image.fromarray((np.stack([w_r, w_g, w_b], axis=-1) * 255).astype(np.uint8)), wh, 3.0, 0.78)

    # Arcane Magic Circle (512x512 RGBA glowing rune mandala)
    mc = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    md = ImageDraw.Draw(mc)
    cx, cy = 256, 256
    for rad, w, alpha in [(236, 6, 230), (220, 3, 180), (176, 5, 220), (160, 2, 160), (96, 4, 210)]:
        md.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), outline=(255, 255, 255, alpha), width=w)
    # Hexagram / Star geometry
    for rot in (0.0, math.pi / 6.0):
        pts = [
            (cx + math.cos(rot + i * math.pi / 3.0) * 176, cy + math.sin(rot + i * math.pi / 3.0) * 176)
            for i in range(6)
        ]
        for i in range(6):
            md.line((pts[i], pts[(i + 2) % 6]), fill=(255, 255, 255, 190), width=3)
    # Outer arcane tick runes
    for i in range(24):
        ang = i * (2 * math.pi / 24.0)
        x1, y1 = cx + math.cos(ang) * 184, cy + math.sin(ang) * 184
        x2, y2 = cx + math.cos(ang) * 212, cy + math.sin(ang) * 212
        md.line((x1, y1, x2, y2), fill=(255, 255, 255, 210), width=3)
        if i % 2 == 0:
            rx, ry = cx + math.cos(ang) * 198, cy + math.sin(ang) * 198
            md.ellipse((rx - 5, ry - 5, rx + 5, ry + 5), fill=(255, 255, 255, 230))
    # Soft glow pass
    glow = mc.filter(ImageFilter.GaussianBlur(radius=6))
    mc = Image.alpha_composite(glow, mc)
    mc.save(os.path.join(TEX_DIR, "magic_circle.png"))


# ---------------------------------------------------------------------------
# 2. High-Res 4x Supersampled Painterly 8-Dir Character & NPC Sprites
# ---------------------------------------------------------------------------
def shade_color(rgb, factor):
    return tuple(max(0, min(255, int(c * factor))) for c in rgb)


def draw_shaded_ellipse(draw: ImageDraw.ImageDraw, bbox, base_rgb, outline=(36, 26, 38, 255), outline_w=6):
    x0, y0, x1, y1 = bbox
    w, h = x1 - x0, y1 - y0
    # Shadow base
    draw.ellipse(bbox, fill=(*shade_color(base_rgb, 0.72), 255), outline=outline, width=outline_w)
    # Midtone shifted upper-left
    draw.ellipse(
        (x0 + w * 0.06, y0 + h * 0.05, x1 - w * 0.14, y1 - h * 0.16),
        fill=(*base_rgb, 255),
    )
    # Warm specular highlight
    draw.ellipse(
        (x0 + w * 0.16, y0 + h * 0.12, x0 + w * 0.52, y0 + h * 0.42),
        fill=(*shade_color(base_rgb, 1.24), 210),
    )


def draw_chibi_character(
    spec: dict,
    direction: int,  # 0=S, 1=SW, 2=W, 3=NW, 4=N, 5=NE, 6=E, 7=SE
    frame: int,      # 0=Idle, 1=WalkA, 2=WalkB, 3=Attack/Cast
    size: int = 128,
) -> Image.Image:
    S = size * 4  # 512x512 supersampled canvas
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    ink = (34, 24, 38, 255)
    skin = spec.get("skin", (252, 220, 194))
    hair = spec["hair"]
    tunic = spec["tunic"]
    accent = spec["accent"]
    pants = spec.get("pants", (64, 58, 78))
    boots = spec.get("boots", (92, 60, 42))
    eye_col = spec.get("eyes", (46, 118, 212))
    hat = spec.get("hat", "none")
    weapon = spec.get("weapon", "dagger")
    cape = spec.get("cape", None)

    # Mirror east-facing directions from west-facing for clean consistency
    flip_x = direction in (5, 6, 7)
    canon_dir = {0: 0, 1: 1, 2: 2, 3: 3, 4: 4, 5: 3, 6: 2, 7: 1}[direction]
    facing_back = canon_dir in (3, 4)
    facing_side = canon_dir in (1, 2, 3)
    side_shift = -18 if canon_dir == 2 else (-10 if canon_dir in (1, 3) else 0)

    # Animation offsets
    bob = 0
    leg_l, leg_r = 0, 0
    arm_swing = 0
    atk_reach = 0
    if frame == 1:
        bob = -10
        leg_l, leg_r = -18, 18
        arm_swing = 16
    elif frame == 2:
        bob = -8
        leg_l, leg_r = 18, -18
        arm_swing = -16
    elif frame == 3:
        bob = -14
        atk_reach = 46

    cx = S // 2
    base_y = int(S * 0.88) + bob

    # Soft ground contact shadow
    d.ellipse((cx - 84, S - 74, cx + 84, S - 34), fill=(18, 16, 28, 95))

    # Cape (behind body when facing front)
    if cape and not facing_back:
        cape_pts = [
            (cx - 56, base_y - 165),
            (cx + 56, base_y - 165),
            (cx + 82 + (14 if frame in (1, 2) else 0), base_y - 26),
            (cx - 82 - (14 if frame in (1, 2) else 0), base_y - 26),
        ]
        d.polygon(cape_pts, fill=(*shade_color(cape, 0.8), 255), outline=ink)

    # Legs & Boots
    lx = cx - 26 + (leg_l // 2 if facing_side else 0)
    rx = cx + 26 + (leg_r // 2 if facing_side else 0)
    ly_off = max(0, -leg_l // 2)
    ry_off = max(0, -leg_r // 2)
    d.rounded_rectangle((lx - 18, base_y - 78 - ly_off, lx + 18, base_y - 12 - ly_off), radius=14, fill=(*pants, 255), outline=ink, width=6)
    d.rounded_rectangle((rx - 18, base_y - 78 - ry_off, rx + 18, base_y - 12 - ry_off), radius=14, fill=(*pants, 255), outline=ink, width=6)
    draw_shaded_ellipse(d, (lx - 22, base_y - 36 - ly_off, lx + 22, base_y + 2 - ly_off), boots, ink, 6)
    draw_shaded_ellipse(d, (rx - 22, base_y - 36 - ry_off, rx + 22, base_y + 2 - ry_off), boots, ink, 6)

    # Torso / Tunic / Robe
    torso_top = base_y - 196
    torso_bot = base_y - 62
    d.rounded_rectangle((cx - 58, torso_top, cx + 58, torso_bot), radius=34, fill=(*shade_color(tunic, 0.78), 255), outline=ink, width=7)
    d.rounded_rectangle((cx - 50, torso_top + 6, cx + 44, torso_bot - 10), radius=28, fill=(*tunic, 255))
    # Chest armor / sash / belt accent
    d.rectangle((cx - 54, torso_bot - 36, cx + 54, torso_bot - 14), fill=(*accent, 255), outline=ink, width=5)
    d.ellipse((cx - 12 + side_shift // 2, torso_bot - 36, cx + 12 + side_shift // 2, torso_bot - 12), fill=(248, 212, 92, 255), outline=ink, width=4)
    # Shoulder pauldrons / collar
    draw_shaded_ellipse(d, (cx - 72, torso_top - 4, cx - 22, torso_top + 46), accent, ink, 6)
    draw_shaded_ellipse(d, (cx + 22, torso_top - 4, cx + 72, torso_top + 46), accent, ink, 6)

    # Back cape if facing back
    if cape and facing_back:
        cape_pts = [
            (cx - 54, torso_top + 10),
            (cx + 54, torso_top + 10),
            (cx + 76, base_y - 32),
            (cx - 76, base_y - 32),
        ]
        d.polygon(cape_pts, fill=(*cape, 255), outline=ink)
        d.line((cx - 54, torso_top + 10, cx - 76, base_y - 32), fill=ink, width=6)
        d.line((cx + 54, torso_top + 10, cx + 76, base_y - 32), fill=ink, width=6)

    # Arms & Hands
    d.ellipse((cx - 84, torso_top + 38 + arm_swing, cx - 44, torso_top + 78 + arm_swing), fill=(*skin, 255), outline=ink, width=6)
    d.ellipse((cx + 44 - atk_reach // 2, torso_top + 38 - arm_swing - atk_reach // 3, cx + 84 - atk_reach // 2, torso_top + 78 - arm_swing - atk_reach // 3), fill=(*skin, 255), outline=ink, width=6)

    # Weapon (rendered crisply with metallic highlight)
    wx = cx + 68 - atk_reach // 2
    wy = torso_top + 54 - arm_swing - atk_reach // 2
    if weapon == "sword":
        if frame == 3:
            # Dynamic diagonal slash
            d.polygon([(wx - 14, wy - 10), (wx + 110, wy - 76), (wx + 124, wy - 56), (wx + 6, wy + 12)], fill=(228, 238, 250, 255), outline=ink)
            d.arc((wx - 20, wy - 120, wx + 150, wy + 40), 280, 40, fill=(255, 245, 190, 220), width=12)
        else:
            d.polygon([(wx - 10, wy), (wx + 14, wy), (wx + 18, wy - 124), (wx + 2, wy - 148), (wx - 14, wy - 124)], fill=(214, 226, 242, 255), outline=ink)
            d.line((wx + 2, wy - 10, wx + 2, wy - 134), fill=(255, 255, 255, 220), width=5)
        d.rectangle((wx - 24, wy - 12, wx + 28, wy + 6), fill=(226, 178, 66, 255), outline=ink, width=5)
    elif weapon == "staff":
        d.line((wx, wy + 52, wx + 12, wy - 132), fill=(122, 76, 44, 255), width=14)
        orb_c = (110, 225, 255) if frame != 3 else (255, 165, 80)
        draw_shaded_ellipse(d, (wx - 18, wy - 166, wx + 42, wy - 106), orb_c, ink, 6)
        if frame == 3:
            d.ellipse((wx - 34, wy - 182, wx + 58, wy - 90), outline=(255, 230, 140, 210), width=8)
    elif weapon == "bow":
        d.arc((wx - 30, wy - 96, wx + 46, wy + 70), 260, 100, fill=(148, 92, 46, 255), width=14)
        d.line((wx + 8, wy - 92, wx + 8, wy + 66), fill=(235, 228, 210, 255), width=4)
        if frame == 3:
            d.line((wx - 24, wy - 12, wx + 84, wy - 12), fill=(255, 232, 150, 255), width=7)
    elif weapon == "hammer":
        d.line((wx, wy + 34, wx, wy - 84), fill=(116, 74, 42, 255), width=14)
        d.rounded_rectangle((wx - 36, wy - 116, wx + 36, wy - 66), radius=10, fill=(150, 160, 178, 255), outline=ink, width=6)
    elif weapon == "dagger":
        d.polygon([(wx - 6, wy), (wx + 12, wy), (wx + 4, wy - 76)], fill=(212, 222, 236, 255), outline=ink)
        d.rectangle((wx - 16, wy - 6, wx + 20, wy + 6), fill=(192, 148, 62, 255), outline=ink, width=4)

    # Head (classic RO anime-chibi large expressive head)
    head_cy = torso_top - 72
    hx0, hy0, hx1, hy1 = cx - 86, head_cy - 84, cx + 86, head_cy + 80
    # Back hair volume
    draw_shaded_ellipse(d, (hx0 - 12, hy0 - 10, hx1 + 12, hy1 + 18), hair, ink, 7)

    if not facing_back:
        # Face
        draw_shaded_ellipse(d, (hx0 + 8, hy0 + 18, hx1 - 8, hy1 - 4), skin, ink, 6)
        # Anime Eyes
        ex_l = cx - 32 + side_shift
        ex_r = cx + 24 + side_shift
        ey = head_cy + 8
        for ex in (ex_l, ex_r):
            if abs(ex - cx) < 62:
                d.ellipse((ex - 14, ey - 18, ex + 14, ey + 18), fill=(255, 255, 255, 255), outline=ink, width=4)
                d.ellipse((ex - 9, ey - 11, ex + 9, ey + 13), fill=(*eye_col, 255))
                d.ellipse((ex - 5, ey - 5, ex + 5, ey + 7), fill=(24, 24, 38, 255))
                d.ellipse((ex - 8, ey - 12, ex - 1, ey - 4), fill=(255, 255, 255, 255))
        # Soft blush cheeks
        d.ellipse((ex_l - 22, ey + 16, ex_l + 4, ey + 30), fill=(248, 154, 154, 125))
        d.ellipse((ex_r - 4, ey + 16, ex_r + 22, ey + 30), fill=(248, 154, 154, 125))
        # Front bangs
        bang_pts = [
            (hx0 - 6, hy0 + 42),
            (cx - 56, hy0 - 14),
            (cx, hy0 - 22),
            (cx + 56, hy0 - 14),
            (hx1 + 6, hy0 + 42),
            (cx + 42, hy0 + 62),
            (cx + 12, hy0 + 36),
            (cx - 10, hy0 + 66),
            (cx - 42, hy0 + 38),
        ]
        d.polygon(bang_pts, fill=(*hair, 255), outline=ink)
        # Hair specular sheen arc
        d.arc((hx0 + 24, hy0 + 6, hx1 - 24, hy0 + 68), 205, 335, fill=(*shade_color(hair, 1.38), 200), width=10)
    else:
        # Back of head hair highlight
        d.arc((hx0 + 20, hy0 + 18, hx1 - 20, hy0 + 96), 200, 340, fill=(*shade_color(hair, 1.3), 185), width=10)

    # Iconic RO Headgear!
    if hat == "wizard":
        # Classic pointed Mage/Wizard hat with gold band
        d.ellipse((cx - 126, hy0 - 16, cx + 126, hy0 + 44), fill=(*shade_color(tunic, 0.85), 255), outline=ink, width=7)
        d.polygon([(cx - 78, hy0 + 12), (cx + 78, hy0 + 12), (cx + 28, hy0 - 128)], fill=(*tunic, 255), outline=ink)
        d.line((cx - 72, hy0 + 4, cx + 72, hy0 + 4), fill=(245, 206, 78, 255), width=14)
    elif hat == "helm":
        # Swordsman winged circlet / steel browguard
        d.arc((hx0 - 8, hy0 - 14, hx1 + 8, hy0 + 78), 185, 355, fill=(210, 222, 238, 255), width=22)
        d.polygon([(hx0 - 26, hy0 + 24), (hx0 + 4, hy0 + 12), (hx0 - 4, hy0 - 32)], fill=(255, 250, 235, 255), outline=ink)
        d.polygon([(hx1 + 26, hy0 + 24), (hx1 - 4, hy0 + 12), (hx1 + 4, hy0 - 32)], fill=(255, 250, 235, 255), outline=ink)
    elif hat == "archer_hood":
        # Classic RO Apple/Feather Archer cap
        d.arc((hx0 - 10, hy0 - 18, hx1 + 10, hy0 + 82), 180, 360, fill=(*tunic, 255), width=28)
        d.polygon([(cx + 38, hy0 - 4), (cx + 96, hy0 - 68), (cx + 68, hy0 - 18)], fill=(246, 224, 92, 255), outline=ink)
    elif hat == "kafra_band":
        # Iconic Kafra white frilly headband
        d.arc((hx0 - 6, hy0 - 14, hx1 + 6, hy0 + 68), 195, 345, fill=(250, 252, 255, 255), width=20)
    elif hat == "goggles":
        # Blacksmith goggles
        d.rounded_rectangle((cx - 64, hy0 - 6, cx - 10, hy0 + 36), radius=14, fill=(102, 212, 245, 255), outline=(145, 95, 45, 255), width=8)
        d.rounded_rectangle((cx + 10, hy0 - 6, cx + 64, hy0 + 36), radius=14, fill=(102, 212, 245, 255), outline=(145, 95, 45, 255), width=8)

    if flip_x:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img.resize((size, size), Image.Resampling.LANCZOS)


def generate_character_sheets():
    players = {
        "novice": dict(hair=(196, 134, 72), tunic=(236, 228, 212), accent=(182, 128, 72), pants=(96, 86, 78), weapon="dagger", hat="none", eyes=(58, 132, 196)),
        "swordsman": dict(hair=(72, 108, 178), tunic=(188, 52, 62), accent=(214, 222, 236), cape=(178, 38, 48), weapon="sword", hat="helm", eyes=(42, 148, 226)),
        "mage": dict(hair=(142, 92, 198), tunic=(58, 86, 176), accent=(238, 198, 78), cape=(44, 62, 136), weapon="staff", hat="wizard", eyes=(178, 86, 238)),
        "archer": dict(hair=(224, 174, 66), tunic=(56, 138, 78), accent=(168, 114, 58), cape=(46, 106, 62), weapon="bow", hat="archer_hood", eyes=(64, 178, 92)),
    }
    for name, spec in players.items():
        sheet = Image.new("RGBA", (128 * 4, 128 * 8), (0, 0, 0, 0))
        for d_idx in range(8):
            for f_idx in range(4):
                cell = draw_chibi_character(spec, d_idx, f_idx, 128)
                sheet.paste(cell, (f_idx * 128, d_idx * 128))
        sheet.save(os.path.join(SPR_PLAYER, f"{name}.png"))
        sprite_to_normal_map(sheet, strength=3.2).save(os.path.join(SPR_PLAYER, f"{name}_normal.png"))

    npcs = {
        "kafra": dict(hair=(66, 106, 188), tunic=(52, 88, 168), accent=(248, 250, 255), weapon="none", hat="kafra_band", eyes=(44, 132, 232)),
        "blacksmith": dict(hair=(164, 72, 42), tunic=(114, 78, 54), accent=(182, 188, 198), weapon="hammer", hat="goggles", eyes=(188, 96, 38)),
        "merchant": dict(hair=(138, 98, 54), tunic=(188, 134, 48), accent=(114, 68, 36), weapon="none", hat="none", eyes=(92, 144, 62)),
        "job_master": dict(hair=(242, 224, 162), tunic=(238, 240, 248), accent=(232, 188, 66), cape=(68, 104, 198), weapon="sword", hat="helm", eyes=(226, 168, 42)),
    }
    for name, spec in npcs.items():
        sheet = Image.new("RGBA", (128 * 4, 128 * 8), (0, 0, 0, 0))
        for d_idx in range(8):
            for f_idx in range(4):
                cell = draw_chibi_character(spec, d_idx, f_idx, 128)
                sheet.paste(cell, (f_idx * 128, d_idx * 128))
        sheet.save(os.path.join(SPR_NPC, f"{name}.png"))
        sprite_to_normal_map(sheet, strength=3.0).save(os.path.join(SPR_NPC, f"{name}_normal.png"))


# ---------------------------------------------------------------------------
# 3. High-Res Monster Spritesheets (RO-inspired Iconic Silhouettes)
# ---------------------------------------------------------------------------
def draw_monster_frame(kind: str, frame: int, is_attack: bool, size: int = 128) -> Image.Image:
    S = size * 4
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (32, 22, 36, 255)
    cx, cy = S // 2, int(S * 0.62)

    sq = [1.0, 1.08, 0.92, 1.12][frame % 4]
    st = [1.0, 0.92, 1.09, 0.88][frame % 4]
    hop = [0, 6, -24, -10][frame % 4]
    if is_attack:
        hop = [-6, -28, 8, 0][frame % 4]

    # Contact shadow
    d.ellipse((cx - int(S * 0.24), int(S * 0.80), cx + int(S * 0.24), int(S * 0.91)), fill=(16, 14, 24, 95))

    if kind in ("poring", "drops"):
        col = (248, 134, 164) if kind == "poring" else (252, 178, 86)
        w = int(S * 0.28 * sq)
        h = int(S * 0.24 * st)
        y = cy + 44 + hop
        # Translucent glossy slime dome
        draw_shaded_ellipse(d, (cx - w, y - h, cx + w, y + int(h * 0.55)), col, ink, 7)
        # Cute top droplet tip
        d.polygon([(cx - 26, y - h + 16), (cx + 26, y - h + 16), (cx, y - h - 42)], fill=(*col, 255), outline=ink)
        # Glossy anime slime shine
        d.ellipse((cx - int(w * 0.65), y - int(h * 0.65), cx - int(w * 0.22), y - int(h * 0.22)), fill=(255, 245, 250, 220))
        # Cute RO Poring eyes & smile
        d.ellipse((cx - 38, y - 14, cx - 20, y + 8), fill=ink)
        d.ellipse((cx + 20, y - 14, cx + 38, y + 8), fill=ink)
        d.ellipse((cx - 34, y - 10, cx - 26, y - 2), fill=(255, 255, 255, 255))
        d.ellipse((cx + 24, y - 10, cx + 32, y - 2), fill=(255, 255, 255, 255))
        d.arc((cx - 18, y - 4, cx + 18, y + 22), 15, 165, fill=ink, width=6)

    elif kind == "lunatic":
        y = cy + 32 + hop
        # Long bunny ears
        draw_shaded_ellipse(d, (cx - 64, y - 178, cx - 18, y - 54), (242, 238, 246), ink, 6)
        draw_shaded_ellipse(d, (cx + 18, y - 178, cx + 64, y - 54), (242, 238, 246), ink, 6)
        d.ellipse((cx - 50, y - 154, cx - 30, y - 74), fill=(248, 178, 196, 255))
        d.ellipse((cx + 30, y - 154, cx + 50, y - 74), fill=(248, 178, 196, 255))
        # Fluffy round body
        draw_shaded_ellipse(d, (cx - 106, y - 82, cx + 106, y + 66), (244, 242, 250), ink, 7)
        d.ellipse((cx - 42, y - 26, cx - 20, y - 2), fill=(208, 54, 72, 255))
        d.ellipse((cx + 20, y - 26, cx + 42, y - 2), fill=(208, 54, 72, 255))

    elif kind == "hornet":
        y = cy - 28 + int(math.sin(frame * 1.6) * 20)
        # Translucent fluttering wings
        wing_up = -26 if frame % 2 == 0 else 14
        d.ellipse((cx - 134, y - 92 + wing_up, cx - 10, y - 8 + wing_up), fill=(210, 242, 255, 175), outline=ink, width=5)
        d.ellipse((cx + 10, y - 92 + wing_up, cx + 134, y - 8 + wing_up), fill=(210, 242, 255, 175), outline=ink, width=5)
        draw_shaded_ellipse(d, (cx - 88, y - 56, cx + 88, y + 62), (246, 202, 54), ink, 7)
        # Black stripes
        d.rectangle((cx - 72, y - 8, cx + 72, y + 12), fill=ink)
        d.rectangle((cx - 60, y + 26, cx + 60, y + 42), fill=ink)
        d.ellipse((cx - 38, y - 34, cx - 14, y - 12), fill=(224, 48, 48, 255), outline=ink, width=4)
        d.ellipse((cx + 14, y - 34, cx + 38, y - 12), fill=(224, 48, 48, 255), outline=ink, width=4)

    elif kind == "wolf":
        y = cy + 28 + hop
        # Ears
        d.polygon([(cx - 86, y - 62), (cx - 52, y - 144), (cx - 16, y - 78)], fill=(124, 134, 152, 255), outline=ink)
        d.polygon([(cx + 86, y - 62), (cx + 52, y - 144), (cx + 16, y - 78)], fill=(124, 134, 152, 255), outline=ink)
        # Body + Mane
        draw_shaded_ellipse(d, (cx - 126, y - 64, cx + 126, y + 72), (118, 128, 146), ink, 7)
        draw_shaded_ellipse(d, (cx - 86, y - 96, cx + 86, y + 24), (146, 156, 176), ink, 7)
        # Glowing amber wolf eyes
        d.ellipse((cx - 44, y - 48, cx - 18, y - 24), fill=(255, 206, 56, 255), outline=ink, width=4)
        d.ellipse((cx + 18, y - 48, cx + 44, y - 24), fill=(255, 206, 56, 255), outline=ink, width=4)
        # Fangs
        d.polygon([(cx - 26, y + 2), (cx - 14, y + 26), (cx - 4, y + 2)], fill=(255, 255, 255, 255), outline=ink)
        d.polygon([(cx + 4, y + 2), (cx + 14, y + 26), (cx + 26, y + 2)], fill=(255, 255, 255, 255), outline=ink)

    elif kind == "willow":
        y = cy + 16 + hop // 2
        # Gnarled treant trunk
        d.rounded_rectangle((cx - 72, y - 94, cx + 72, y + 92), radius=28, fill=(116, 78, 48, 255), outline=ink, width=7)
        # Lush leaf crown
        draw_shaded_ellipse(d, (cx - 134, y - 188, cx + 134, y - 46), (62, 148, 66), ink, 7)
        draw_shaded_ellipse(d, (cx - 94, y - 216, cx + 94, y - 96), (86, 178, 78), ink, 6)
        # Glowing hollow eyes
        d.ellipse((cx - 38, y - 40, cx - 12, y - 14), fill=(255, 224, 96, 255), outline=ink, width=4)
        d.ellipse((cx + 12, y - 40, cx + 38, y - 14), fill=(255, 224, 96, 255), outline=ink, width=4)

    elif kind == "spore":
        y = cy + 32 + hop
        # Mushroom stalk
        d.rounded_rectangle((cx - 48, y - 22, cx + 48, y + 76), radius=24, fill=(238, 224, 198, 255), outline=ink, width=7)
        # Spotted crimson cap
        draw_shaded_ellipse(d, (cx - 128, y - 138, cx + 128, y + 6), (206, 62, 58), ink, 7)
        for sx, sy, sr in [(-64, -84, 22), (54, -92, 20), (0, -112, 18), (-16, -54, 16), (78, -46, 15)]:
            d.ellipse((cx + sx - sr, y + sy - sr, cx + sx + sr, y + sy + sr), fill=(252, 244, 228, 230))
        d.ellipse((cx - 26, y + 10, cx - 12, y + 28), fill=ink)
        d.ellipse((cx + 12, y + 10, cx + 26, y + 28), fill=ink)

    elif kind == "skeleton":
        y = cy + 12 + hop
        # Ribcage + bone armor
        d.rounded_rectangle((cx - 48, y - 28, cx + 48, y + 68), radius=18, fill=(224, 220, 206, 255), outline=ink, width=7)
        for ry in (-6, 16, 38):
            d.line((cx - 36, y + ry, cx + 36, y + ry), fill=ink, width=6)
        # Skull
        draw_shaded_ellipse(d, (cx - 72, y - 152, cx + 72, y - 16), (236, 232, 218), ink, 7)
        # Glowing cyan/purple undead sockets
        d.ellipse((cx - 42, y - 102, cx - 14, y - 70), fill=(28, 22, 42, 255))
        d.ellipse((cx + 14, y - 102, cx + 42, y - 70), fill=(28, 22, 42, 255))
        d.ellipse((cx - 34, y - 92, cx - 22, y - 80), fill=(110, 240, 255, 255))
        d.ellipse((cx + 22, y - 92, cx + 34, y - 80), fill=(110, 240, 255, 255))
        # Rusty blade
        d.polygon([(cx + 68, y + 26), (cx + 88, y + 26), (cx + 108, y - 110), (cx + 76, y - 96)], fill=(168, 178, 194, 255), outline=ink)

    elif kind == "gargoyle":
        y = cy - 16 + int(math.sin(frame * 1.5) * 18)
        # Bat stone wings
        d.polygon([(cx - 48, y - 24), (cx - 188, y - 124), (cx - 154, y + 48), (cx - 56, y + 22)], fill=(94, 98, 118, 255), outline=ink)
        d.polygon([(cx + 48, y - 24), (cx + 188, y - 124), (cx + 154, y + 48), (cx + 56, y + 22)], fill=(94, 98, 118, 255), outline=ink)
        draw_shaded_ellipse(d, (cx - 66, y - 92, cx + 66, y + 72), (118, 122, 144), ink, 7)
        # Horns
        d.polygon([(cx - 48, y - 82), (cx - 78, y - 164), (cx - 18, y - 92)], fill=(76, 78, 96, 255), outline=ink)
        d.polygon([(cx + 48, y - 82), (cx + 78, y - 164), (cx + 18, y - 92)], fill=(76, 78, 96, 255), outline=ink)
        d.ellipse((cx - 34, y - 48, cx - 12, y - 26), fill=(255, 92, 62, 255))
        d.ellipse((cx + 12, y - 48, cx + 34, y - 26), fill=(255, 92, 62, 255))

    elif kind == "dark_lord_mvp":
        # Towering horned MVP Boss with crimson-purple aura, jagged crown, rib armor, and sweeping scythe
        y = cy + 20 + hop // 2
        sway = int(math.sin(frame * 1.57) * 14)
        # Fiery purple/crimson boss aura rings
        d.ellipse((cx - 350, y - 340, cx + 350, y + 230), fill=(118, 22, 152, 46))
        d.ellipse((cx - 265, y - 270, cx + 265, y + 190), fill=(212, 42, 78, 52))
        # Tattered dark-royal cloak with flowing hem
        d.polygon([
            (cx - 172, y - 148), (cx + 172, y - 148),
            (cx + 250 + sway, y + 232), (cx + 90, y + 188),
            (cx, y + 242), (cx - 90, y + 188), (cx - 250 + sway, y + 232)
        ], fill=(48, 20, 68, 255), outline=ink)
        # Spiked obsidian shoulder pauldrons
        d.polygon([(cx - 210, y - 132), (cx - 110, y - 188), (cx - 88, y - 92)], fill=(86, 46, 118, 255), outline=ink)
        d.polygon([(cx + 210, y - 132), (cx + 110, y - 188), (cx + 88, y - 92)], fill=(86, 46, 118, 255), outline=ink)
        # Obsidian armored torso + glowing golden ribcage crest
        draw_shaded_ellipse(d, (cx - 136, y - 160, cx + 136, y + 124), (72, 36, 102), ink, 10)
        for ry_off, rw in [(-76, 86), (-38, 72), (0, 56), (36, 38)]:
            d.line((cx - rw, y + ry_off, cx + rw, y + ry_off), fill=(242, 194, 72, 255), width=14)
        d.line((cx, y - 92, cx, y + 66), fill=(242, 194, 72, 255), width=16)
        # Towering horned skull helm
        draw_shaded_ellipse(d, (cx - 104, y - 324, cx + 104, y - 114), (226, 218, 236), ink, 10)
        # Curved demon horns (sweeping outward cleanly)
        d.polygon([(cx - 88, y - 270), (cx - 224, y - 418), (cx - 150, y - 302), (cx - 56, y - 296)], fill=(198, 48, 62, 255), outline=ink)
        d.polygon([(cx + 88, y - 270), (cx + 224, y - 418), (cx + 150, y - 302), (cx + 56, y - 296)], fill=(198, 48, 62, 255), outline=ink)
        # Golden jagged crown between horns
        d.polygon([(cx - 64, y - 308), (cx - 42, y - 376), (cx - 14, y - 326), (cx, y - 392), (cx + 14, y - 326), (cx + 42, y - 376), (cx + 64, y - 308)], fill=(246, 198, 68, 255), outline=ink)
        # Blazing crimson eyes & skull jaw
        d.ellipse((cx - 58, y - 236, cx - 16, y - 196), fill=(28, 12, 32, 255))
        d.ellipse((cx + 16, y - 236, cx + 58, y - 196), fill=(28, 12, 32, 255))
        d.ellipse((cx - 48, y - 228, cx - 24, y - 204), fill=(255, 72, 48, 255))
        d.ellipse((cx + 24, y - 228, cx + 48, y - 204), fill=(255, 72, 48, 255))
        d.rectangle((cx - 44, y - 156, cx + 44, y - 134), fill=(36, 22, 46, 255))
        for tx in (-28, -10, 10, 28):
            d.line((cx + tx, y - 156, cx + tx, y - 134), fill=(230, 224, 236, 255), width=6)
        # Giant War Scythe held cleanly to the right, sweeping outward
        sx = cx + 216 + (44 if is_attack else 0)
        d.line((sx - 18, y + 210, sx + 12, y - 310), fill=(98, 64, 122, 255), width=24)
        d.polygon([(sx + 10, y - 312), (sx + 168, y - 248), (sx + 124, y - 168), (sx + 12, y - 242)], fill=(242, 86, 114, 255), outline=ink)
        d.line((sx + 14, y - 304, sx + 158, y - 246), fill=(255, 220, 232, 230), width=8)

    return img.resize((size, size), Image.Resampling.LANCZOS)


def generate_monster_sheets():
    standard = ["poring", "drops", "lunatic", "hornet", "wolf", "willow", "spore", "skeleton", "gargoyle"]
    for name in standard:
        sheet = Image.new("RGBA", (128 * 4, 128 * 2), (0, 0, 0, 0))
        for f in range(4):
            sheet.paste(draw_monster_frame(name, f, False, 128), (f * 128, 0))
            sheet.paste(draw_monster_frame(name, f, True, 128), (f * 128, 128))
        sheet.save(os.path.join(SPR_MON, f"{name}.png"))
        sprite_to_normal_map(sheet, strength=3.4).save(os.path.join(SPR_MON, f"{name}_normal.png"))

    # Towering 256x256 MVP Boss
    boss_sheet = Image.new("RGBA", (256 * 4, 256 * 2), (0, 0, 0, 0))
    for f in range(4):
        boss_sheet.paste(draw_monster_frame("dark_lord_mvp", f, False, 256), (f * 256, 0))
        boss_sheet.paste(draw_monster_frame("dark_lord_mvp", f, True, 256), (f * 256, 256))
    boss_sheet.save(os.path.join(SPR_MON, "dark_lord_mvp.png"))
    sprite_to_normal_map(boss_sheet, strength=3.6).save(os.path.join(SPR_MON, "dark_lord_mvp_normal.png"))


# ---------------------------------------------------------------------------
# 4. Crisp 48x48 RPG UI Icons
# ---------------------------------------------------------------------------
def generate_icons():
    specs = {
        "red_potion": ((228, 56, 72), "bottle"),
        "blue_potion": ((56, 132, 236), "bottle"),
        "card": ((242, 198, 72), "card"),
        "sword": ((196, 212, 234), "blade"),
        "staff": ((142, 94, 224), "orb"),
        "bow": ((176, 118, 62), "bow"),
        "armor": ((124, 148, 186), "shield"),
        "ore": ((238, 178, 56), "gem"),
        "skill_bash": ((236, 92, 54), "burst"),
        "skill_magnum": ((255, 138, 42), "burst"),
        "skill_fire": ((255, 86, 36), "flame"),
        "skill_cold": ((76, 198, 255), "crystal"),
        "skill_storm": ((122, 168, 255), "crystal"),
        "skill_arrow": ((92, 212, 118), "bow"),
        "skill_heal": ((120, 246, 168), "cross"),
    }
    for name, (col, shape) in specs.items():
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        # Ornate dark slate RPG frame
        d.rounded_rectangle((4, 4, 92, 92), radius=14, fill=(28, 34, 48, 245), outline=(196, 168, 108, 255), width=4)
        d.rounded_rectangle((10, 10, 86, 86), radius=10, fill=(*shade_color(col, 0.35), 255))
        if shape == "bottle":
            d.ellipse((24, 34, 72, 80), fill=(*col, 255), outline=(255, 255, 255, 220), width=4)
            d.rectangle((38, 18, 58, 38), fill=(214, 178, 128, 255), outline=(255, 255, 255, 200), width=3)
        elif shape == "card":
            d.rounded_rectangle((22, 16, 74, 80), radius=8, fill=(246, 232, 182, 255), outline=(*col, 255), width=5)
            d.polygon([(48, 28), (62, 48), (48, 68), (34, 48)], fill=(*col, 255))
        elif shape == "blade":
            d.polygon([(26, 72), (68, 20), (76, 28), (34, 80)], fill=(*col, 255), outline=(255, 255, 255, 220))
            d.line((22, 58, 44, 80), fill=(238, 192, 72, 255), width=7)
        elif shape == "orb":
            d.line((24, 76, 62, 38), fill=(142, 92, 52, 255), width=8)
            d.ellipse((46, 18, 78, 50), fill=(*col, 255), outline=(255, 255, 255, 230), width=4)
        elif shape == "bow":
            d.arc((22, 18, 70, 78), 260, 100, fill=(*col, 255), width=8)
            d.line((46, 20, 46, 76), fill=(245, 240, 220, 255), width=3)
            d.line((22, 48, 76, 48), fill=(255, 234, 148, 255), width=5)
        elif shape == "shield":
            d.polygon([(48, 18), (74, 30), (68, 64), (48, 80), (28, 64), (22, 30)], fill=(*col, 255), outline=(255, 240, 190, 240))
        elif shape == "gem":
            d.polygon([(48, 16), (76, 42), (62, 78), (34, 78), (20, 42)], fill=(*col, 255), outline=(255, 248, 210, 240))
        elif shape == "burst":
            pts = []
            for i in range(12):
                ang = i * math.pi / 6
                r = 32 if i % 2 == 0 else 15
                pts.append((48 + math.cos(ang) * r, 48 + math.sin(ang) * r))
            d.polygon(pts, fill=(*col, 255), outline=(255, 246, 196, 255))
        elif shape == "flame":
            d.polygon([(48, 14), (72, 52), (62, 78), (34, 78), (24, 52)], fill=(*col, 255), outline=(255, 232, 128, 255))
            d.ellipse((38, 46, 58, 72), fill=(255, 238, 142, 255))
        elif shape == "crystal":
            d.polygon([(48, 14), (70, 48), (48, 82), (26, 48)], fill=(*col, 255), outline=(232, 252, 255, 255))
        elif shape == "cross":
            d.rectangle((40, 20, 56, 76), fill=(*col, 255))
            d.rectangle((20, 40, 76, 56), fill=(*col, 255))
        img.resize((48, 48), Image.Resampling.LANCZOS).save(os.path.join(ICON_DIR, f"{name}.png"))


if __name__ == "__main__":
    print("Generating PBR textures...")
    generate_pbr_textures()
    print("Generating 8-dir character & NPC spritesheets + normal maps...")
    generate_character_sheets()
    print("Generating monster spritesheets + MVP boss + normal maps...")
    generate_monster_sheets()
    print("Generating RPG icons...")
    generate_icons()
    print("All HD-2D assets generated successfully!")
