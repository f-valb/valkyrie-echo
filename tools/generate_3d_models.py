#!/usr/bin/env python3
"""Generate sculpted, vertex-colored 3D .glb props on the NVIDIA Tesla T4 using TripoSR."""
import os
import sys
import time
from collections import deque

import numpy as np
import torch
import trimesh
from PIL import Image

sys.path.insert(0, "/tmp/TripoSR")
from tsr.system import TSR
from tsr.utils import resize_foreground

RAW_DIR = "/home/ubuntu/repos/valkyrie-echo/assets/raw_gen"
OUT_DIR = "/home/ubuntu/repos/valkyrie-echo/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)


def remove_white_bg(img: Image.Image, thresh: int = 236) -> Image.Image:
    rgba = img.convert("RGBA")
    arr = np.array(rgba)
    h, w, _ = arr.shape
    mask = np.zeros((h, w), dtype=bool)
    is_bg = (arr[:, :, 0] >= thresh) & (arr[:, :, 1] >= thresh) & (arr[:, :, 2] >= thresh)
    q = deque()
    for x in range(w):
        if is_bg[0, x]:
            mask[0, x] = True
            q.append((0, x))
        if is_bg[h - 1, x]:
            mask[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_bg[y, 0] and not mask[y, 0]:
            mask[y, 0] = True
            q.append((y, 0))
        if is_bg[y, w - 1] and not mask[y, w - 1]:
            mask[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not mask[ny, nx] and is_bg[ny, nx]:
                mask[ny, nx] = True
                q.append((ny, nx))
    arr[mask, 3] = 0
    return Image.fromarray(arr)


def prep_for_triposr(path: str) -> Image.Image:
    rgba = remove_white_bg(Image.open(path))
    framed = resize_foreground(rgba, 0.85)
    arr = np.array(framed).astype(np.float32) / 255.0
    rgb = arr[:, :, :3] * arr[:, :, 3:4] + (1.0 - arr[:, :, 3:4]) * 0.5
    return Image.fromarray((rgb * 255.0).astype(np.uint8))


def orient_and_normalize(mesh: trimesh.Trimesh, target_height: float, yaw_deg: float = 0.0) -> trimesh.Trimesh:
    # TripoSR outputs Z-up facing +X/-Y; rotate -90 deg around X to bring Z-up -> Y-up for Godot
    rot_x = trimesh.transformations.rotation_matrix(-np.pi / 2.0, [1, 0, 0])
    mesh.apply_transform(rot_x)
    if yaw_deg != 0.0:
        rot_y = trimesh.transformations.rotation_matrix(np.deg2rad(yaw_deg), [0, 1, 0])
        mesh.apply_transform(rot_y)
    bounds = mesh.bounds
    h = max(1e-4, bounds[1][1] - bounds[0][1])
    scale = target_height / h
    mesh.apply_scale(scale)
    bounds = mesh.bounds
    cx = 0.5 * (bounds[0][0] + bounds[1][0])
    cz = 0.5 * (bounds[0][2] + bounds[1][2])
    min_y = bounds[0][1]
    mesh.apply_translation([-cx, -min_y, -cz])
    # Fix winding if needed so normals point outward
    trimesh.repair.fix_normals(mesh)
    return mesh


def main() -> None:
    device = "cuda:0" if torch.cuda.is_available() else "cpu"
    print(f"Loading TripoSR on {device}...", flush=True)
    t0 = time.time()
    model = TSR.from_pretrained(
        "stabilityai/TripoSR",
        config_name="config.yaml",
        weight_name="model.ckpt",
    )
    model.renderer.set_chunk_size(8192)
    model.to(device)
    print(f"Model loaded in {time.time() - t0:.1f}s", flush=True)

    targets = [
        ("prop_fountain.png", "fountain.glb", 4.6, 0.0),
        ("prop_house.png", "house.glb", 6.2, -90.0),
        ("prop_tree_meadow.png", "tree_meadow.glb", 6.8, 0.0),
        ("prop_tree_woods.png", "tree_woods.glb", 8.5, 0.0),
    ]

    for src_name, dst_name, target_h, yaw_deg in targets:
        src_path = os.path.join(RAW_DIR, src_name)
        dst_path = os.path.join(OUT_DIR, dst_name)
        if not os.path.exists(src_path):
            print(f"SKIP missing {src_path}", flush=True)
            continue
        t1 = time.time()
        img = prep_for_triposr(src_path)
        with torch.no_grad():
            scene_codes = model([img], device=device)
        meshes = model.extract_mesh(scene_codes, has_vertex_color=True, resolution=256)
        mesh = orient_and_normalize(meshes[0], target_h, yaw_deg)
        mesh.export(dst_path)
        print(
            f"Generated {dst_name}: {len(mesh.vertices)} verts, {len(mesh.faces)} faces in {time.time() - t1:.1f}s",
            flush=True,
        )


if __name__ == "__main__":
    main()
