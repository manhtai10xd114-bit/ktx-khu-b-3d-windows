#!/usr/bin/env python3
"""
High-Poly Sculpted glTF 2.0 (.glb) & PBR Texture Generator for KTX Khu B 3D (Godot 4 Forward+).
Generates smooth organic 3D articulated humans (Lumion-style, zero boxy primitives),
glowing Lotus Arch Pavilion, realistic multi-branch trees/palms, and 1K-2K PBR textures.
"""
import os, json, math, struct, io
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD_DIR = os.path.join(ROOT, "assets", "models")
TEX_DIR = os.path.join(ROOT, "assets", "textures")
os.makedirs(MOD_DIR, exist_ok=True)
os.makedirs(TEX_DIR, exist_ok=True)

# ============================================================
# 1. MINIMAL ZERO-DEPENDENCY GLB (glTF 2.0 BINARY) EXPORTER
# ============================================================
class MeshBuilder:
    def __init__(self):
        self.pos = []
        self.norm = []
        self.uv = []
        self.idx = []

    def add_loft(self, rings, u_wrap=True, cap_bottom=False, cap_top=False, v_range=(0.0, 1.0), u_range=(0.0, 1.0)):
        """
        rings: list of (N, 3) numpy arrays representing closed cross-section rings from bottom to top.
        Produces smooth vertex normals across all rings!
        """
        n_rings = len(rings)
        n_seg = len(rings[0])
        # Duplicate seam vertex for clean UV wrapping
        cols = n_seg + (1 if u_wrap else 0)
        grid = np.zeros((n_rings, cols, 3), dtype=np.float32)
        for i, ring in enumerate(rings):
            grid[i, :n_seg] = ring
            if u_wrap:
                grid[i, n_seg] = ring[0]

        # Compute smooth analytical surface normals via central finite differences
        normals = np.zeros_like(grid)
        for i in range(n_rings):
            i0 = max(0, i - 1)
            i1 = min(n_rings - 1, i + 1)
            for j in range(cols):
                if u_wrap:
                    j0 = (j - 1) % n_seg
                    j1 = (j + 1) % n_seg
                else:
                    j0 = max(0, j - 1)
                    j1 = min(cols - 1, j + 1)
                du = grid[i, j1] - grid[i, j0]
                dv = grid[i1, j] - grid[i0, j]
                # Outward normal: du x dv (rings go CCW in XZ from +X toward -Z in Y-up)
                n = np.cross(dv, du)
                ln = np.linalg.norm(n)
                if ln < 1e-6:
                    # Fallback radial normal from ring center
                    ctr = grid[i, :n_seg].mean(axis=0)
                    n = grid[i, j] - ctr
                    ln = np.linalg.norm(n)
                    if ln < 1e-6:
                        n = np.array([0.0, 1.0 if i == n_rings - 1 else -1.0, 0.0], dtype=np.float32)
                        ln = 1.0
                normals[i, j] = n / ln

        base = len(self.pos)
        v0, v1 = v_range
        u0, u1 = u_range
        for i in range(n_rings):
            vf = v0 + (v1 - v0) * (i / max(1, n_rings - 1))
            for j in range(cols):
                uf = u0 + (u1 - u0) * (j / max(1, cols - 1))
                self.pos.append(grid[i, j].tolist())
                self.norm.append(normals[i, j].tolist())
                self.uv.append([uf, vf])

        for i in range(n_rings - 1):
            for j in range(cols - 1):
                a = base + i * cols + j
                b = base + i * cols + (j + 1)
                c = base + (i + 1) * cols + (j + 1)
                d = base + (i + 1) * cols + j
                self.idx.extend([a, c, b, a, d, c])

        if cap_bottom:
            ctr = grid[0, :n_seg].mean(axis=0)
            ci = len(self.pos)
            self.pos.append(ctr.tolist())
            self.norm.append([0.0, -1.0, 0.0])
            self.uv.append([0.5 * (u0 + u1), v0])
            for j in range(n_seg):
                a = base + j
                b = base + (j + 1)
                self.idx.extend([ci, a, b])

        if cap_top:
            ctr = grid[-1, :n_seg].mean(axis=0)
            ci = len(self.pos)
            self.pos.append(ctr.tolist())
            self.norm.append([0.0, 1.0, 0.0])
            self.uv.append([0.5 * (u0 + u1), v1])
            top_base = base + (n_rings - 1) * cols
            for j in range(n_seg):
                a = top_base + j
                b = top_base + (j + 1)
                self.idx.extend([ci, b, a])

    def add_quad(self, p0, p1, p2, p3, uv0=(0,0), uv1=(1,0), uv2=(1,1), uv3=(0,1), double_sided=False):
        p0, p1, p2, p3 = [np.array(p, dtype=np.float32) for p in (p0, p1, p2, p3)]
        n = np.cross(p1 - p0, p2 - p0)
        ln = np.linalg.norm(n)
        n = (n / ln) if ln > 1e-6 else np.array([0.0, 1.0, 0.0], dtype=np.float32)
        b = len(self.pos)
        for p, u in ((p0, uv0), (p1, uv1), (p2, uv2), (p3, uv3)):
            self.pos.append(p.tolist())
            self.norm.append(n.tolist())
            self.uv.append(list(u))
        self.idx.extend([b, b+1, b+2, b, b+2, b+3])
        if double_sided:
            b2 = len(self.pos)
            for p, u in ((p0, uv0), (p3, uv3), (p2, uv2), (p1, uv1)):
                self.pos.append(p.tolist())
                self.norm.append((-n).tolist())
                self.uv.append(list(u))
            self.idx.extend([b2, b2+1, b2+2, b2, b2+2, b2+3])

    def add_tube_along_curve(self, pts, radii, n_seg=10, cap_ends=True, v_range=(0.0, 1.0)):
        """Sweep a smooth circular tube along a 3D polyline pts with per-point radius."""
        pts = np.asarray(pts, dtype=np.float32)
        rings = []
        up_ref = np.array([0.0, 1.0, 0.0], dtype=np.float32)
        for i in range(len(pts)):
            if i == 0:
                tang = pts[1] - pts[0]
            elif i == len(pts) - 1:
                tang = pts[-1] - pts[-2]
            else:
                tang = pts[i + 1] - pts[i - 1]
            tang = tang / (np.linalg.norm(tang) + 1e-6)
            ref = up_ref if abs(np.dot(tang, up_ref)) < 0.92 else np.array([1.0, 0.0, 0.0], dtype=np.float32)
            side = np.cross(ref, tang)
            side = side / (np.linalg.norm(side) + 1e-6)
            binorm = np.cross(tang, side)
            r = radii[i]
            ring = []
            for j in range(n_seg):
                a = 2.0 * math.pi * j / n_seg
                ring.append(pts[i] + (math.cos(a) * side + math.sin(a) * binorm) * r)
            rings.append(np.array(ring, dtype=np.float32))
        self.add_loft(rings, u_wrap=True, cap_bottom=cap_ends, cap_top=cap_ends, v_range=v_range)


def write_glb(filepath, nodes_spec, materials_spec, images_png_bytes=None):
    """
    Export multi-node, multi-material binary glTF 2.0 (.glb).
    nodes_spec: list of dicts: {
        "name": str,
        "translation": [x,y,z] (optional),
        "primitives": list of (MeshBuilder, mat_index)
    }
    materials_spec: list of glTF material dicts
    images_png_bytes: list of raw PNG bytes
    """
    bin_chunks = bytearray()
    buffer_views = []
    accessors = []
    gltf_images = []
    gltf_textures = []
    gltf_samplers = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]

    def append_bin(data: bytes, target=None):
        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        offset = len(bin_chunks)
        bin_chunks.extend(data)
        bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
        if target is not None:
            bv["target"] = target
        idx = len(buffer_views)
        buffer_views.append(bv)
        return idx

    if images_png_bytes:
        for png_b in images_png_bytes:
            bv_idx = append_bin(png_b)
            img_idx = len(gltf_images)
            gltf_images.append({"bufferView": bv_idx, "mimeType": "image/png"})
            gltf_textures.append({"sampler": 0, "source": img_idx})

    gltf_meshes = []
    gltf_nodes = []
    root_children = []

    for node in nodes_spec:
        prims = []
        for mb, mat_i in node["primitives"]:
            if not mb.idx:
                continue
            pos_arr = np.asarray(mb.pos, dtype=np.float32)
            norm_arr = np.asarray(mb.norm, dtype=np.float32)
            uv_arr = np.asarray(mb.uv, dtype=np.float32)
            idx_arr = np.asarray(mb.idx, dtype=np.uint32)

            bv_pos = append_bin(pos_arr.tobytes(), 34962)
            bv_norm = append_bin(norm_arr.tobytes(), 34962)
            bv_uv = append_bin(uv_arr.tobytes(), 34962)
            bv_idx = append_bin(idx_arr.tobytes(), 34963)

            acc_pos = len(accessors)
            accessors.append({
                "bufferView": bv_pos, "componentType": 5126, "count": len(pos_arr), "type": "VEC3",
                "min": pos_arr.min(axis=0).tolist(), "max": pos_arr.max(axis=0).tolist()
            })
            acc_norm = len(accessors)
            accessors.append({
                "bufferView": bv_norm, "componentType": 5126, "count": len(norm_arr), "type": "VEC3"
            })
            acc_uv = len(accessors)
            accessors.append({
                "bufferView": bv_uv, "componentType": 5126, "count": len(uv_arr), "type": "VEC2"
            })
            acc_idx = len(accessors)
            accessors.append({
                "bufferView": bv_idx, "componentType": 5125, "count": len(idx_arr), "type": "SCALAR"
            })
            prims.append({
                "attributes": {"POSITION": acc_pos, "NORMAL": acc_norm, "TEXCOORD_0": acc_uv},
                "indices": acc_idx,
                "material": mat_i
            })
        mesh_idx = len(gltf_meshes)
        gltf_meshes.append({"name": node["name"] + "_Mesh", "primitives": prims})
        nd = {"name": node["name"], "mesh": mesh_idx}
        if "translation" in node:
            nd["translation"] = node["translation"]
        node_idx = len(gltf_nodes)
        gltf_nodes.append(nd)
        root_children.append(node_idx)

    # Wrap all under a clean Root node
    root_idx = len(gltf_nodes)
    gltf_nodes.append({"name": "Root", "children": root_children})

    while len(bin_chunks) % 4 != 0:
        bin_chunks.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "KTX_KhuB_AssetGen"},
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": [root_idx]}],
        "nodes": gltf_nodes,
        "meshes": gltf_meshes,
        "materials": materials_spec,
        "buffers": [{"byteLength": len(bin_chunks)}],
        "bufferViews": buffer_views,
        "accessors": accessors
    }
    if gltf_images:
        gltf["samplers"] = gltf_samplers
        gltf["images"] = gltf_images
        gltf["textures"] = gltf_textures

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    with open(filepath, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total_len))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
        f.write(bin_chunks)


def pil_to_png_bytes(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


# ============================================================
# 2. REALISTIC SMOOTH SCULPTED 3D HUMANS (LUMION ARCHVIZ STYLE)
# ============================================================
def ellipse_ring(cx, y, cz, rx, rz, n_seg=18, z_shift_fn=None):
    pts = []
    for j in range(n_seg):
        a = 2.0 * math.pi * j / n_seg
        x = cx + rx * math.cos(a)
        z = cz + rz * math.sin(a)
        if z_shift_fn:
            z += z_shift_fn(a)
        pts.append([x, y, z])
    return np.array(pts, dtype=np.float32)


def build_human_archetype(idx: int, spec: dict):
    """
    Build an anatomically proportioned, smooth-shaded 3D human with separate articulated
    LeftLeg, RightLeg, LeftArm, RightArm, and UpperBody nodes for realistic walking animation!
    Y-up coordinate system (Godot native), facing +Z, feet at Y = 0.0.
    """
    h = spec["height"]
    s = h / 1.72
    female = spec["female"]
    skirt = spec.get("skirt", False)
    shorts = spec.get("shorts", False)
    backpack = spec.get("backpack", False)
    ponytail = spec.get("ponytail", False)
    long_hair = spec.get("long_hair", False)

    # --- Paint crisp 512x512 clothing/skin/face/hair texture atlas ---
    # UV Layout:
    # V in [0.00..0.38]: Torso clothing (striped polo, graphic tee, jacket, collared shirt)
    # V in [0.38..0.68]: Pants / Jeans / Skirt / Shoes
    # V in [0.68..0.86]: Skin + Face (front around U=0.25 -> +Z faces +Z where sin(a)=+1 at a=pi/2 -> U=0.25)
    # V in [0.86..1.00]: Hair & Backpack leather/fabric
    W, H = 512, 512
    img = Image.new("RGB", (W, H), (220, 180, 155))
    dr = ImageDraw.Draw(img)

    # Note: In glTF, V=0 is top of image, V=1 is bottom of image!
    # 1. Torso fabric: y in [0 .. 195] (V 0.0..0.38)
    shirt_c = spec["shirt"]
    dr.rectangle([0, 0, W, 195], fill=shirt_c)
    if spec.get("stripes"):
        for sy in range(6, 192, 14):
            dr.rectangle([0, sy, W, sy + 5], fill=spec["stripes"])
        # Polo collar detail near V=0.35
        dr.rectangle([0, 174, W, 195], fill=spec["stripes"])
    elif spec.get("graphic_tee"):
        # Subtle grey artistic print on chest (around U=0.25 -> x=128)
        cx = 128
        for k in range(18):
            ang = k * 0.42
            rx = cx + int(math.cos(ang) * (10 + k * 1.4))
            ry = 110 + int(math.sin(ang) * (14 + k * 1.2))
            dr.ellipse([rx-8, ry-6, rx+8, ry+6], fill=(95, 102, 114))
        dr.ellipse([cx-18, 92, cx+18, 128], outline=(65, 72, 82), width=3)
    elif spec.get("jacket_zip"):
        # Vertical silver zipper + collar seam
        dr.rectangle([124, 0, 132, 195], fill=(215, 220, 230))
        dr.line([(0, 175), (W, 175)], fill=(180, 30, 110), width=4)
    # Fabric micro-shading folds
    for fx in range(0, W, 16):
        dr.line([(fx, 0), (fx, 195)], fill=tuple(max(0, c - 10) for c in shirt_c), width=1)

    # 2. Pants / Jeans / Skirt + Shoes: y in [195 .. 348] (V 0.38..0.68)
    pants_c = spec["pants"]
    shoe_c = spec["shoe"]
    dr.rectangle([0, 195, W, 316], fill=pants_c)
    # Denim texture/seam
    for px in range(0, W, 10):
        dr.line([(px, 195), (px, 316)], fill=tuple(max(0, c - 9) for c in pants_c), width=1)
    if shorts or skirt:
        # Exposed lower leg skin band between V=0.53..0.62
        dr.rectangle([0, 272, W, 318], fill=spec["skin"])
    # Shoes band: y in [316 .. 348] (V 0.62..0.68)
    dr.rectangle([0, 316, W, 348], fill=shoe_c)
    dr.rectangle([0, 340, W, 348], fill=(230, 232, 236))  # sneaker sole rim

    # 3. Skin + realistic face features: y in [348 .. 440] (V 0.68..0.86)
    skin_c = spec["skin"]
    dr.rectangle([0, 348, W, 440], fill=skin_c)
    # Face front is at a = pi/2 -> U = 0.25 -> x = 128; V from bottom of head (0.70) to top (0.85)
    # Note: v_range for head runs bottom->top = 0.70 -> 0.85 -> y = 358 (chin) to 435 (crown)
    # Wait: in PIL y increases downward, so V=0.70 (chin) is y=358 and V=0.85 (crown) is y=435!
    # Wait: if chin is y=358 and crown is y=435, eyes are at y=396, mouth at y=375!
    fx = 128
    # Eyebrows & eyes (subtle realistic archviz tones)
    hair_c = spec["hair"]
    dr.ellipse([fx - 26, 392, fx - 12, 400], fill=(42, 34, 30))
    dr.ellipse([fx + 12, 392, fx + 26, 400], fill=(42, 34, 30))
    dr.line([(fx - 28, 404), (fx - 10, 406)], fill=hair_c, width=3)
    dr.line([(fx + 10, 406), (fx + 28, 404)], fill=hair_c, width=3)
    # Subtle nose shadow & lips
    dr.line([(fx, 382), (fx, 396)], fill=tuple(max(0, c - 24) for c in skin_c), width=3)
    lip_c = (195, 108, 108) if female else (175, 112, 102)
    dr.ellipse([fx - 12, 370, fx + 12, 377], fill=lip_c)
    # Hair hairline at top & back of head (U around 0.60..0.95 and 0.0..0.08, and top V > 0.82)
    dr.rectangle([0, 422, W, 440], fill=hair_c)
    dr.rectangle([225, 370, W, 440], fill=hair_c)
    dr.rectangle([0, 370, 35, 440], fill=hair_c)

    # 4. Hair & Backpack swatch: y in [440 .. 512] (V 0.86..1.00)
    dr.rectangle([0, 440, 256, 512], fill=hair_c)
    for hx in range(0, 256, 6):
        dr.line([(hx, 440), (hx, 512)], fill=tuple(min(255, c + 12) for c in hair_c), width=1)
    bp_c = spec.get("backpack_col", (92, 66, 44))
    dr.rectangle([256, 440, W, 512], fill=bp_c)
    dr.rectangle([272, 468, 496, 480], fill=tuple(max(0, c - 25) for c in bp_c))  # pocket seam

    img = img.filter(ImageFilter.SMOOTH)
    png_bytes = pil_to_png_bytes(img)

    # --- Build Smooth Sculpted Body Parts ---
    # 1. UpperBody node (Pelvis + Torso + Neck + Head + Hair + Optional Skirt/Backpack)
    ub = MeshBuilder()
    # Pelvis & Torso loft (y = 0.84 -> 1.46)
    hip_rx = (0.175 if female else 0.168) * s
    waist_rx = (0.132 if female else 0.155) * s
    chest_rx = (0.168 if female else 0.205) * s
    sh_rx = (0.185 if female else 0.228) * s
    torso_stations = [
        (0.84, hip_rx * 0.94, 0.105 * s, 0.0),
        (0.92, hip_rx,        0.115 * s, 0.0),
        (1.02, waist_rx,      0.098 * s, 0.0),
        (1.14, (waist_rx + chest_rx) * 0.5, 0.112 * s, 0.006 * s),
        (1.26, chest_rx,      (0.128 if female else 0.118) * s, (0.018 if female else 0.008) * s),
        (1.36, sh_rx,         0.108 * s, 0.0),
        (1.42, sh_rx * 0.82,  0.088 * s, 0.0),
        (1.45, 0.068 * s,     0.064 * s, 0.0),
    ]
    ub.add_loft(
        [ellipse_ring(0.0, y * s, cz, rx, rz, 20) for (y, rx, rz, cz) in torso_stations],
        u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.02, 0.36)
    )
    # Skirt flare if applicable
    if skirt:
        skirt_st = [
            (0.48, hip_rx * 1.16, 0.132 * s),
            (0.66, hip_rx * 1.08, 0.122 * s),
            (0.84, hip_rx * 1.03, 0.116 * s),
            (0.94, hip_rx * 0.96, 0.108 * s),
        ]
        ub.add_loft(
            [ellipse_ring(0.0, y * s, 0.0, rx, rz, 20) for (y, rx, rz) in skirt_st],
            u_wrap=True, cap_bottom=False, cap_top=True, v_range=(0.40, 0.52)
        )
    # Neck (y = 1.43 -> 1.52)
    neck_st = [
        (1.43, 0.056 * s, 0.056 * s),
        (1.48, 0.050 * s, 0.050 * s),
        (1.52, 0.054 * s, 0.054 * s),
    ]
    ub.add_loft(
        [ellipse_ring(0.0, y * s, 0.005 * s, rx, rz, 14) for (y, rx, rz) in neck_st],
        u_wrap=True, v_range=(0.69, 0.71)
    )
    # Sculpted Head (y = 1.50 -> 1.73) with realistic oval cranium & chin taper
    head_st = [
        (1.50, 0.042 * s, 0.052 * s, 0.014 * s),
        (1.53, 0.068 * s, 0.082 * s, 0.015 * s),
        (1.57, 0.082 * s, 0.096 * s, 0.012 * s),
        (1.61, 0.088 * s, 0.102 * s, 0.008 * s),
        (1.65, 0.088 * s, 0.104 * s, 0.004 * s),
        (1.69, 0.078 * s, 0.094 * s, 0.000 * s),
        (1.72, 0.050 * s, 0.062 * s, -0.002 * s),
        (1.735, 0.010 * s, 0.012 * s, -0.002 * s),
    ]
    ub.add_loft(
        [ellipse_ring(0.0, y * s, cz, rx, rz, 20) for (y, rx, rz, cz) in head_st],
        u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.70, 0.85)
    )
    # Sculpted Hair volume (long hair or ponytail!)
    if long_hair:
        lh_st = [
            (1.26, 0.125 * s, 0.055 * s, -0.088 * s),
            (1.40, 0.118 * s, 0.068 * s, -0.072 * s),
            (1.54, 0.104 * s, 0.088 * s, -0.036 * s),
            (1.65, 0.096 * s, 0.106 * s, -0.010 * s),
            (1.725, 0.062 * s, 0.072 * s, -0.006 * s),
        ]
        ub.add_loft(
            [ellipse_ring(0.0, y * s, cz, rx, rz, 16) for (y, rx, rz, cz) in lh_st],
            u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.88, 0.98), u_range=(0.05, 0.45)
        )
    elif ponytail:
        pt_pts = [
            [0.0, 1.63 * s, -0.10 * s],
            [0.01 * s, 1.56 * s, -0.155 * s],
            [0.015 * s, 1.44 * s, -0.175 * s],
            [0.02 * s, 1.32 * s, -0.165 * s],
            [0.02 * s, 1.24 * s, -0.150 * s],
        ]
        ub.add_tube_along_curve(pt_pts, [0.024*s, 0.042*s, 0.038*s, 0.028*s, 0.010*s], n_seg=10, v_range=(0.88, 0.98))

    # Optional sculpted 3D Backpack on back (-Z side)
    if backpack:
        bp_st = [
            (1.02, 0.148 * s, 0.072 * s, -0.165 * s),
            (1.12, 0.158 * s, 0.084 * s, -0.172 * s),
            (1.26, 0.152 * s, 0.082 * s, -0.168 * s),
            (1.37, 0.130 * s, 0.066 * s, -0.150 * s),
            (1.41, 0.075 * s, 0.038 * s, -0.130 * s),
        ]
        ub.add_loft(
            [ellipse_ring(0.0, y * s, cz, rx, rz, 14) for (y, rx, rz, cz) in bp_st],
            u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.88, 0.98), u_range=(0.55, 0.95)
        )

    # 2. Left & Right Articulated Legs (origin at hip joint Y = 0.88 * s, X = +-0.095 * s)
    def build_leg(side_sign):
        mb = MeshBuilder()
        # Local coordinates relative to hip pivot (0, 0, 0) down to foot (-0.88 * s)
        leg_st = [
            (-0.88, 0.048 * s, 0.095 * s, 0.038 * s),  # shoe bottom
            (-0.82, 0.046 * s, 0.088 * s, 0.030 * s),  # shoe upper
            (-0.77, 0.038 * s, 0.042 * s, 0.000 * s),  # ankle
            (-0.56, 0.054 * s, 0.056 * s, -0.008 * s), # calf
            (-0.42, 0.052 * s, 0.054 * s, 0.004 * s),  # knee
            (-0.20, 0.070 * s, 0.074 * s, 0.000 * s),  # mid-thigh
            ( 0.00, 0.082 * s, 0.084 * s, 0.000 * s),  # hip socket
        ]
        # Map V from shoe (0.67) up to hip (0.40) -> note leg_st[0] is bottom (shoe)
        mb.add_loft(
            [ellipse_ring(0.0, y * s, cz, rx, rz, 14) for (y, rx, rz, cz) in leg_st],
            u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.67, 0.40)
        )
        return mb

    # 3. Left & Right Articulated Arms (origin at shoulder pivot Y = 1.38 * s, X = +-sh_rx)
    def build_arm(side_sign):
        mb = MeshBuilder()
        # Upper sleeve (shirt fabric V=0.05..0.30) + forearm/hand (skin V=0.71..0.76)
        slv_len = -0.52 if spec.get("long_sleeve") else -0.22
        arm_upper = [
            (slv_len, side_sign * 0.025 * s, 0.044 * s, 0.044 * s, 0.01 * s),
            (slv_len * 0.5, side_sign * 0.015 * s, 0.048 * s, 0.048 * s, 0.00 * s),
            (0.00, 0.0, 0.055 * s, 0.055 * s, 0.00 * s),
        ]
        mb.add_loft(
            [ellipse_ring(cx, y * s, cz, rx, rz, 12) for (y, cx, rx, rz, cz) in arm_upper],
            u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.05, 0.25)
        )
        arm_lower = [
            (-0.62, side_sign * 0.028 * s, 0.024 * s, 0.036 * s, 0.045 * s), # fingers
            (-0.54, side_sign * 0.028 * s, 0.028 * s, 0.038 * s, 0.038 * s), # palm
            (-0.50, side_sign * 0.028 * s, 0.026 * s, 0.028 * s, 0.032 * s), # wrist
            (-0.34, side_sign * 0.030 * s, 0.038 * s, 0.040 * s, 0.012 * s), # forearm
            (slv_len + 0.02, side_sign * 0.025 * s, 0.040 * s, 0.040 * s, 0.008 * s),
        ]
        mb.add_loft(
            [ellipse_ring(cx, y * s, cz, rx, rz, 12) for (y, cx, rx, rz, cz) in arm_lower],
            u_wrap=True, cap_bottom=True, cap_top=True, v_range=(0.71, 0.76)
        )
        return mb

    nodes = [
        {"name": "UpperBody", "primitives": [(ub, 0)]},
        {"name": "LeftLeg",  "translation": [ 0.095 * s, 0.88 * s, 0.0], "primitives": [(build_leg(1), 0)]},
        {"name": "RightLeg", "translation": [-0.095 * s, 0.88 * s, 0.0], "primitives": [(build_leg(-1), 0)]},
        {"name": "LeftArm",  "translation": [ (sh_rx + 0.025 * s), 1.38 * s, 0.0], "primitives": [(build_arm(1), 0)]},
        {"name": "RightArm", "translation": [-(sh_rx + 0.025 * s), 1.38 * s, 0.0], "primitives": [(build_arm(-1), 0)]},
    ]
    mats = [{
        "name": f"HumanMat_{idx}",
        "pbrMetallicRoughness": {
            "baseColorTexture": {"index": 0},
            "metallicFactor": 0.04,
            "roughnessFactor": 0.72
        }
    }]
    out_path = os.path.join(MOD_DIR, f"human_{idx}.glb")
    write_glb(out_path, nodes, mats, [png_bytes])
    print(f"Generated {os.path.basename(out_path)}")


# ============================================================
# 3. GLOWING PINK-MAGENTA LOTUS PAVILION (MATCHING REFERENCE!)
# ============================================================
def build_lotus_pavilion():
    """
    Sculpts the iconic illuminated Lotus Canopy + 16 curving cyan-white fiber light ribs +
    luminous halo ring & RGB LED tips (exact architectural style of reference image!).
    Origin at deck level Y = 0.0.
    """
    petal_mb = MeshBuilder()
    rib_mb = MeshBuilder()
    cyan_arch_mb = MeshBuilder()
    orb_mb = MeshBuilder()

    # Paint glowing pink-magenta-white lotus petal gradient texture
    img = Image.new("RGB", (256, 256), (255, 255, 255))
    dr = ImageDraw.Draw(img)
    for y in range(256):
        v = y / 255.0  # 0=base(white-pink), 1=tip(rich magenta-pink)
        r = 255
        g = int(245 * (1.0 - v * 0.72))
        b = int(252 * (1.0 - v * 0.14))
        dr.line([(0, y), (255, y)], fill=(r, g, b))
    # Subtle magenta vein lines along petal
    for u in (0.18, 0.35, 0.50, 0.65, 0.82):
        x = int(u * 255)
        dr.line([(128, 0), (x, 255)], fill=(235, 70, 195), width=2)
    # Dark outer magenta rim outline
    dr.rectangle([0, 0, 10, 255], fill=(165, 25, 130))
    dr.rectangle([245, 0, 255, 255], fill=(165, 25, 130))
    petal_png = pil_to_png_bytes(img)

    # Central glowing sculptural stem
    stem_pts = [[0.0, y, 0.0] for y in np.linspace(0.0, 2.8, 8)]
    cyan_arch_mb.add_tube_along_curve(stem_pts, [0.42, 0.34, 0.28, 0.25, 0.28, 0.36, 0.50, 0.65], n_seg=14)

    # Build 2 tiers of sculpted double-curved lotus petals (inner tall + outer sweeping)
    tiers = [
        {"n": 10, "r_len": 4.4, "h_tip": 6.4, "w_max": 1.45, "phase": 0.0,  "y0": 2.3},
        {"n": 12, "r_len": 7.6, "h_tip": 5.3, "w_max": 1.85, "phase": 0.26, "y0": 2.0},
    ]
    for tier in tiers:
        for k in range(tier["n"]):
            ang = tier["phase"] + 2.0 * math.pi * k / tier["n"]
            ca, sa = math.cos(ang), math.sin(ang)
            tx, tz = -sa, ca  # tangent perpendicular to radial direction
            n_u, n_v = 7, 10
            grid = np.zeros((n_v, n_u, 3), dtype=np.float32)
            for iv in range(n_v):
                vf = iv / (n_v - 1)
                # Graceful upward & outward S-curve
                rad = 0.45 + tier["r_len"] * (vf ** 1.08)
                yy = tier["y0"] + (tier["h_tip"] - tier["y0"]) * math.sin(vf * math.pi * 0.56) + 0.55 * math.sin(vf * math.pi)
                half_w = tier["w_max"] * math.sin(vf * math.pi) ** 0.72
                for iu in range(n_u):
                    uf = (iu / (n_u - 1)) * 2.0 - 1.0  # -1..+1
                    cup = (1.0 - uf * uf) * 0.42 * math.sin(vf * math.pi)
                    px = ca * rad + tx * (uf * half_w)
                    pz = sa * rad + tz * (uf * half_w)
                    py = yy - cup
                    grid[iv, iu] = [px, py, pz]
            # Emit double-sided smooth petal quads
            for iv in range(n_v - 1):
                v0 = iv / (n_v - 1)
                v1 = (iv + 1) / (n_v - 1)
                for iu in range(n_u - 1):
                    u0 = iu / (n_u - 1)
                    u1 = (iu + 1) / (n_u - 1)
                    petal_mb.add_quad(
                        grid[iv, iu], grid[iv, iu+1], grid[iv+1, iu+1], grid[iv+1, iu],
                        (u0, v0), (u1, v0), (u1, v1), (u0, v1), double_sided=True
                    )
            # Outer structural outline rib along left/right edges
            rib_mb.add_tube_along_curve(grid[:, 0], [0.045] * n_v, n_seg=6, cap_ends=False)
            rib_mb.add_tube_along_curve(grid[:, -1], [0.045] * n_v, n_seg=6, cap_ends=False)

    # 16 Sweeping Outward-Curving Illuminated White-Cyan Light Ribs + Horizontal Halo Ring!
    n_ribs = 16
    for k in range(n_ribs):
        ang = 2.0 * math.pi * k / n_ribs
        ca, sa = math.cos(ang), math.sin(ang)
        h_top = 8.4 + 1.1 * math.sin(k * 1.9)
        pts = []
        for s_i in range(12):
            f = s_i / 11.0
            rad = 4.6 + 5.2 * (f ** 1.35)
            yy = f * h_top
            pts.append([ca * rad, yy, sa * rad])
        cyan_arch_mb.add_tube_along_curve(pts, [0.075 * (1.0 - 0.35 * (i / 11.0)) for i in range(12)], n_seg=8)
        # Small glowing RGB LED orb at tip of each arch rib!
        tip = pts[-1]
        orb_rings = [
            ellipse_ring(tip[0], tip[1] - 0.14, tip[2], 0.03, 0.03, 8),
            ellipse_ring(tip[0], tip[1] - 0.07, tip[2], 0.12, 0.12, 8),
            ellipse_ring(tip[0], tip[1],        tip[2], 0.15, 0.15, 8),
            ellipse_ring(tip[0], tip[1] + 0.07, tip[2], 0.12, 0.12, 8),
            ellipse_ring(tip[0], tip[1] + 0.14, tip[2], 0.03, 0.03, 8),
        ]
        orb_mb.add_loft(orb_rings, u_wrap=True, cap_bottom=True, cap_top=True)

    # Horizontal luminous halo ring linking all 16 arches at Y = 6.2m, R = 8.2m
    halo_pts = [[8.2 * math.cos(2 * math.pi * i / 48), 6.2, 8.2 * math.sin(2 * math.pi * i / 48)] for i in range(49)]
    cyan_arch_mb.add_tube_along_curve(halo_pts, [0.08] * 49, n_seg=8, cap_ends=False)

    mats = [
        {
            "name": "LotusPetalGlow",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.05, "roughnessFactor": 0.25},
            "emissiveTexture": {"index": 0},
            "emissiveFactor": [1.0, 0.85, 0.96],
            "doubleSided": True
        },
        {
            "name": "LotusSteelRib",
            "pbrMetallicRoughness": {"baseColorFactor": [0.22, 0.06, 0.20, 1.0], "metallicFactor": 0.7, "roughnessFactor": 0.3}
        },
        {
            "name": "CyanLightArch",
            "pbrMetallicRoughness": {"baseColorFactor": [0.85, 1.0, 0.98, 1.0], "metallicFactor": 0.1, "roughnessFactor": 0.15},
            "emissiveFactor": [0.65, 1.0, 0.96]
        },
        {
            "name": "TipLedOrb",
            "pbrMetallicRoughness": {"baseColorFactor": [1.0, 0.55, 0.85, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.1},
            "emissiveFactor": [1.0, 0.45, 0.85]
        }
    ]
    nodes = [{"name": "LotusPavilion", "primitives": [(petal_mb, 0), (rib_mb, 1), (cyan_arch_mb, 2), (orb_mb, 3)]}]
    out_path = os.path.join(MOD_DIR, "lotus_pavilion.glb")
    write_glb(out_path, nodes, mats, [petal_png])
    print("Generated lotus_pavilion.glb")


# ============================================================
# 4. REALISTIC MULTI-BRANCH TROPICAL TREE & ROYAL PALM (.glb)
# ============================================================
def make_leaf_cluster_png():
    """Paint crisp botanical tropical leaf spray with alpha mask."""
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    # Central twig
    dr.line([(128, 250), (128, 36)], fill=(64, 52, 34, 255), width=5)
    # 18 lush pointed botanical leaves radiating from twig
    rng = np.random.default_rng(42)
    for k in range(26):
        t = 0.14 + 0.78 * (k / 25.0)
        by = int(248 - t * 205)
        side = -1 if (k % 2 == 0) else 1
        ang = side * (0.45 + 0.55 * rng.random()) - math.pi * 0.5
        llen = 44 + int(34 * math.sin(t * math.pi))
        lwid = 16 + int(8 * rng.random())
        ex = 128 + int(math.cos(ang) * llen)
        ey = by + int(math.sin(ang) * llen)
        mx = (128 + ex) // 2
        my = (by + ey) // 2
        nx = -int(math.sin(ang) * lwid)
        ny = int(math.cos(ang) * lwid)
        g_val = int(92 + 52 * rng.random())
        r_val = int(28 + 26 * rng.random())
        b_val = int(24 + 20 * rng.random())
        poly = [(128, by), (mx + nx, my + ny), (ex, ey), (mx - nx, my - ny)]
        dr.polygon(poly, fill=(r_val, g_val, b_val, 255))
        dr.line([(128, by), (ex, ey)], fill=(r_val + 18, min(255, g_val + 26), b_val + 12, 255), width=2)
    return pil_to_png_bytes(img)


def build_tropical_tree():
    trunk_mb = MeshBuilder()
    foliage_mb = MeshBuilder()
    leaf_png = make_leaf_cluster_png()

    # Main tapered trunk (Y = 0 -> 3.6m)
    trunk_pts = [[0.0, 0.0, 0.0], [0.06, 1.2, 0.04], [-0.04, 2.5, 0.08], [0.02, 3.6, 0.02]]
    trunk_mb.add_tube_along_curve(trunk_pts, [0.34, 0.24, 0.20, 0.16], n_seg=10)

    # 6 spreading natural limbs + dense crossed alpha leaf boughs
    rng = np.random.default_rng(108)
    for b in range(6):
        ang = b * (2 * math.pi / 6.0) + 0.25 * rng.random()
        ca, sa = math.cos(ang), math.sin(ang)
        r_end = 2.4 + 0.8 * rng.random()
        y_end = 5.4 + 1.4 * rng.random()
        b_pts = [
            [0.02, 3.3, 0.02],
            [ca * r_end * 0.45, 4.3, sa * r_end * 0.45],
            [ca * r_end, y_end, sa * r_end]
        ]
        trunk_mb.add_tube_along_curve(b_pts, [0.14, 0.09, 0.04], n_seg=7)
        # Crown clusters of crossed leaf cards around branch tip & mid-branch
        for sub in range(7):
            cx = ca * r_end * (0.55 + 0.65 * rng.random()) + (rng.random() - 0.5) * 1.4
            cz = sa * r_end * (0.55 + 0.65 * rng.random()) + (rng.random() - 0.5) * 1.4
            cy = y_end - 0.8 + 1.9 * rng.random()
            sz = 1.65 + 0.65 * rng.random()
            a2 = rng.random() * math.pi
            dx, dz = math.cos(a2) * sz, math.sin(a2) * sz
            foliage_mb.add_quad(
                [cx - dx, cy - sz * 0.45, cz - dz], [cx + dx, cy - sz * 0.45, cz + dz],
                [cx + dx, cy + sz * 0.95, cz + dz], [cx - dx, cy + sz * 0.95, cz - dz],
                double_sided=True
            )
            dx2, dz2 = -dz, dx
            foliage_mb.add_quad(
                [cx - dx2, cy - sz * 0.45, cz - dz2], [cx + dx2, cy - sz * 0.45, cz + dz2],
                [cx + dx2, cy + sz * 0.95, cz + dz2], [cx - dx2, cy + sz * 0.95, cz - dz2],
                double_sided=True
            )

    mats = [
        {"name": "TreeBark", "pbrMetallicRoughness": {"baseColorFactor": [0.24, 0.18, 0.13, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.92}},
        {"name": "TropicalLeaf", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.72}, "alphaMode": "MASK", "alphaCutoff": 0.45, "doubleSided": True}
    ]
    nodes = [{"name": "TropicalTree", "primitives": [(trunk_mb, 0), (foliage_mb, 1)]}]
    write_glb(os.path.join(MOD_DIR, "tropical_tree.glb"), nodes, mats, [leaf_png])
    print("Generated tropical_tree.glb")


def build_palm_tree():
    trunk_mb = MeshBuilder()
    frond_mb = MeshBuilder()
    leaf_png = make_leaf_cluster_png()

    # Graceful slightly curved Royal Palm trunk (Y = 0 -> 8.2m)
    pts = [[0.25 * math.sin(f * 1.4), f * 8.2, 0.15 * math.cos(f * 1.2)] for f in np.linspace(0.0, 1.0, 12)]
    rads = [0.34 - 0.16 * f + 0.04 * math.sin(f * math.pi) for f in np.linspace(0.0, 1.0, 12)]
    trunk_mb.add_tube_along_curve(pts, rads, n_seg=10)
    top = pts[-1]

    # 10 graceful arching palm fronds
    for k in range(10):
        ang = 2.0 * math.pi * k / 10.0
        ca, sa = math.cos(ang), math.sin(ang)
        tx, tz = -sa, ca
        n_s = 7
        for s_i in range(n_s - 1):
            f0, f1 = s_i / (n_s - 1), (s_i + 1) / (n_s - 1)
            r0, r1 = 3.4 * f0, 3.4 * f1
            y0 = top[1] + 1.15 * math.sin(f0 * math.pi * 0.72) - 1.35 * (f0 ** 2.2)
            y1 = top[1] + 1.15 * math.sin(f1 * math.pi * 0.72) - 1.35 * (f1 ** 2.2)
            w0 = 0.68 * math.sin(max(0.05, f0) * math.pi)
            w1 = 0.68 * math.sin(max(0.05, f1) * math.pi)
            p0 = [top[0] + ca * r0 - tx * w0, y0 - 0.18 * w0, top[2] + sa * r0 - tz * w0]
            p1 = [top[0] + ca * r0 + tx * w0, y0 - 0.18 * w0, top[2] + sa * r0 + tz * w0]
            p2 = [top[0] + ca * r1 + tx * w1, y1 - 0.18 * w1, top[2] + sa * r1 + tz * w1]
            p3 = [top[0] + ca * r1 - tx * w1, y1 - 0.18 * w1, top[2] + sa * r1 - tz * w1]
            frond_mb.add_quad(p0, p1, p2, p3, (0, f0), (1, f0), (1, f1), (0, f1), double_sided=True)

    mats = [
        {"name": "PalmBark", "pbrMetallicRoughness": {"baseColorFactor": [0.34, 0.30, 0.26, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.88}},
        {"name": "PalmFrond", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.68}, "alphaMode": "MASK", "alphaCutoff": 0.42, "doubleSided": True}
    ]
    nodes = [{"name": "PalmTree", "primitives": [(trunk_mb, 0), (frond_mb, 1)]}]
    write_glb(os.path.join(MOD_DIR, "palm_tree.glb"), nodes, mats, [leaf_png])
    print("Generated palm_tree.glb")


# ============================================================
# 5. HIGH-RES 1K-2K ARCHITECTURAL PBR TEXTURES
# ============================================================
def generate_pbr_textures():
    rng = np.random.default_rng(2026)

    # 1. Glossy Dark Teal-Slate Bridge Deck Tiles (matches reference photo!)
    S = 1024
    alb = np.full((S, S, 3), [36, 56, 68], dtype=np.float32)
    rough = np.full((S, S), 42, dtype=np.float32)  # very glossy (0.16)
    hmap = np.full((S, S), 200, dtype=np.float32)
    # 4x4 architectural tile grid with crisp subtle bevel & recessed grout
    step = S // 4
    for r in range(4):
        for c in range(4):
            y0, y1 = r * step, (r + 1) * step
            x0, x1 = c * step, (c + 1) * step
            tone = 0.90 + 0.18 * rng.random()
            alb[y0:y1, x0:x1] *= tone
            rough[y0:y1, x0:x1] = 34 + 18 * rng.random()
            # Grout border
            g = 7
            alb[y0:y0+g, x0:x1] = [18, 30, 38]
            alb[y1-g:y1, x0:x1] = [18, 30, 38]
            alb[y0:y1, x0:x0+g] = [18, 30, 38]
            alb[y0:y1, x1-g:x1] = [18, 30, 38]
            rough[y0:y0+g, x0:x1] = 210
            rough[y1-g:y1, x0:x1] = 210
            rough[y0:y1, x0:x0+g] = 210
            rough[y0:y1, x1-g:x1] = 210
            hmap[y0:y0+g, x0:x1] = 40
            hmap[y1-g:y1, x0:x1] = 40
            hmap[y0:y1, x0:x0+g] = 40
            hmap[y0:y1, x1-g:x1] = 40
    # Subtle micro-grain
    noise = rng.normal(0, 3.2, (S, S))
    alb = np.clip(alb + noise[:, :, None], 0, 255).astype(np.uint8)
    rough = np.clip(rough + noise * 1.5, 18, 245).astype(np.uint8)
    # Compute tangent-space normal map from height map
    gx = (np.roll(hmap, -1, axis=1) - np.roll(hmap, 1, axis=1)) * 0.025
    gy = (np.roll(hmap, -1, axis=0) - np.roll(hmap, 1, axis=0)) * 0.025
    nz = np.ones_like(gx)
    ln = np.sqrt(gx*gx + gy*gy + nz*nz)
    nmap = np.stack([(-gx/ln)*0.5+0.5, (-gy/ln)*0.5+0.5, (nz/ln)*0.5+0.5], axis=-1)
    Image.fromarray(alb).save(os.path.join(TEX_DIR, "bridge_tile_albedo.png"))
    Image.fromarray(rough).save(os.path.join(TEX_DIR, "bridge_tile_rough.png"))
    Image.fromarray((nmap * 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "bridge_tile_normal.png"))

    # 2. Night Dormitory Facade (Albedo + Warm/Cool Lit Windows Emission Map!)
    DW, DH = 1024, 1024
    d_alb = Image.new("RGB", (DW, DH), (52, 58, 72))
    d_emi = Image.new("RGB", (DW, DH), (0, 0, 0))
    da, de = ImageDraw.Draw(d_alb), ImageDraw.Draw(d_emi)
    cols_n, rows_n = 8, 12
    cw, ch = DW // cols_n, DH // rows_n
    for r in range(rows_n):
        y0 = r * ch
        # Horizontal floor slab & balcony rail
        da.rectangle([0, y0, DW, y0 + 10], fill=(74, 80, 96))
        da.rectangle([0, y0 + ch - 26, DW, y0 + ch - 22], fill=(95, 104, 120))
        for c in range(cols_n):
            x0 = c * cw
            # Recessed balcony & window frame
            wx0, wy0, wx1, wy1 = x0 + 14, y0 + 14, x0 + cw - 14, y0 + ch - 26
            da.rectangle([wx0, wy0, wx1, wy1], fill=(22, 28, 40))
            p = rng.random()
            if p < 0.42:
                # Warm golden student room lamp (matches reference skyline!)
                lit = (255, 224, 152) if p < 0.28 else (225, 240, 255)
                da.rectangle([wx0 + 4, wy0 + 4, wx1 - 4, wy1 - 4], fill=lit)
                de.rectangle([wx0 + 4, wy0 + 4, wx1 - 4, wy1 - 4], fill=lit)
                # Window mullion bar
                mx = (wx0 + wx1) // 2
                da.rectangle([mx - 2, wy0, mx + 2, wy1], fill=(32, 36, 46))
                de.rectangle([mx - 2, wy0, mx + 2, wy1], fill=(0, 0, 0))
    d_alb.save(os.path.join(TEX_DIR, "dorm_night_albedo.png"))
    d_emi.save(os.path.join(TEX_DIR, "dorm_night_emission.png"))

    # 3. Cổng Chính KTX Khu B Granite Monument Signboard (2048x512 Albedo + Golden Backlit Emission!)
    GW, GH = 2048, 512
    g_alb = Image.new("RGB", (GW, GH), (54, 42, 36))
    g_emi = Image.new("RGB", (GW, GH), (0, 0, 0))
    # Polished granite speckle
    ga_arr = np.asarray(g_alb, dtype=np.float32) + rng.normal(0, 7.0, (GH, GW, 3))
    g_alb = Image.fromarray(np.clip(ga_arr, 0, 255).astype(np.uint8))
    ga, ge = ImageDraw.Draw(g_alb), ImageDraw.Draw(g_emi)
    # Try DejaVuSans-Bold for crisp Vietnamese diacritics
    font_paths = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"
    ]
    fpath = next((p for p in font_paths if os.path.exists(p)), None)
    f_big = ImageFont.truetype(fpath, 118) if fpath else ImageFont.load_default()
    f_sub = ImageFont.truetype(fpath, 52) if fpath else ImageFont.load_default()
    # Decorative glowing gold trim lines
    ga.rectangle([40, 28, GW - 40, 42], fill=(248, 206, 84))
    ge.rectangle([40, 28, GW - 40, 42], fill=(255, 200, 64))
    ga.rectangle([40, GH - 42, GW - 40, GH - 28], fill=(248, 206, 84))
    ge.rectangle([40, GH - 42, GW - 40, GH - 28], fill=(255, 200, 64))

    t1 = "KÝ TÚC XÁ KHU B"
    t2 = "ĐẠI HỌC QUỐC GIA TP. HỒ CHÍ MINH"
    bb1 = ga.textbbox((0, 0), t1, font=f_big)
    bb2 = ga.textbbox((0, 0), t2, font=f_sub)
    x1 = (GW - (bb1[2] - bb1[0])) // 2
    x2 = (GW - (bb2[2] - bb2[0])) // 2
    ga.text((x1, 118), t1, font=f_big, fill=(255, 218, 92))
    ge.text((x1, 118), t1, font=f_big, fill=(255, 208, 72))
    ga.text((x2, 305), t2, font=f_sub, fill=(235, 242, 255))
    ge.text((x2, 305), t2, font=f_sub, fill=(140, 220, 255))
    g_alb.save(os.path.join(TEX_DIR, "gate_sign_albedo.png"))
    g_emi.save(os.path.join(TEX_DIR, "gate_sign_emission.png"))

    # 4. Sleek Dark Architectural Asphalt + Smooth Rain Puddle Roughness Map (Xcons Archviz look, zero noisy glare!)
    AS = 512
    # Low-frequency smooth fBm-like puddle height via downsampled & bicubic-upsampled noise
    puddle_lo = Image.fromarray((rng.uniform(0, 255, (16, 16))).astype(np.uint8)).resize((AS, AS), Image.Resampling.BICUBIC)
    puddle_md = Image.fromarray((rng.uniform(0, 255, (48, 48))).astype(np.uint8)).resize((AS, AS), Image.Resampling.BICUBIC)
    puddle_f = (np.asarray(puddle_lo, dtype=np.float32) * 0.65 + np.asarray(puddle_md, dtype=np.float32) * 0.35) / 255.0
    fine_grain = rng.normal(0, 3.2, (AS, AS))
    # Smooth charcoal asphalt albedo (darker inside subtle puddles)
    puddle_mask = np.clip((puddle_f - 0.56) / 0.16, 0.0, 1.0)
    base_as = 44.0 - 14.0 * puddle_mask + fine_grain
    as_alb = np.clip(np.stack([base_as, base_as + 2.0, base_as + 5.0], axis=-1), 20, 66).astype(np.uint8)
    # Roughness: 0.78 on dry matte asphalt -> 0.08 glossy mirror inside smooth puddles!
    as_rough = np.clip((0.78 * (1.0 - puddle_mask) + 0.08 * puddle_mask) * 255.0, 18, 220).astype(np.uint8)
    # Gentle blurred micro-bump normal (flattened inside puddles -> smooth reflections, zero silver sparkle!)
    bump_img = Image.fromarray(np.clip(128.0 + fine_grain * 4.0, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=1.2))
    bump = np.asarray(bump_img, dtype=np.float32) * (1.0 - puddle_mask)
    gx = (np.roll(bump, -1, axis=1) - np.roll(bump, 1, axis=1)) * 0.012
    gy = (np.roll(bump, -1, axis=0) - np.roll(bump, 1, axis=0)) * 0.012
    nz = np.ones_like(gx)
    ln = np.sqrt(gx*gx + gy*gy + nz*nz)
    as_nm = np.stack([(-gx/ln)*0.5+0.5, (-gy/ln)*0.5+0.5, (nz/ln)*0.5+0.5], axis=-1)
    Image.fromarray(as_alb).save(os.path.join(TEX_DIR, "asphalt_albedo.png"))
    Image.fromarray(as_rough).save(os.path.join(TEX_DIR, "asphalt_rough.png"))
    Image.fromarray((as_nm * 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "asphalt_normal.png"))
    print("Generated all PBR PNG textures!")


if __name__ == "__main__":
    human_specs = [
        {"height": 1.76, "female": False, "shirt": (235, 232, 225), "stripes": (44, 52, 68), "pants": (24, 34, 58), "shorts": True, "shoe": (32, 36, 44), "skin": (222, 178, 148), "hair": (48, 36, 28)},
        {"height": 1.65, "female": True,  "shirt": (242, 244, 248), "graphic_tee": True, "pants": (34, 58, 96), "shoe": (96, 54, 32), "skin": (230, 188, 162), "hair": (36, 28, 24), "long_hair": True},
        {"height": 1.75, "female": False, "shirt": (28, 92, 108), "pants": (32, 44, 62), "shoe": (42, 42, 46), "skin": (216, 172, 142), "hair": (26, 24, 26), "backpack": True, "backpack_col": (108, 76, 46)},
        {"height": 1.64, "female": True,  "shirt": (236, 36, 142), "jacket_zip": True, "long_sleeve": True, "pants": (28, 30, 38), "shoe": (34, 34, 38), "skin": (228, 186, 158), "hair": (24, 22, 24), "ponytail": True},
        {"height": 1.78, "female": False, "shirt": (54, 62, 74), "long_sleeve": True, "pants": (34, 36, 42), "shoe": (28, 28, 32), "skin": (218, 174, 144), "hair": (58, 42, 32)},
        {"height": 1.63, "female": True,  "shirt": (212, 116, 128), "long_sleeve": True, "pants": (26, 32, 48), "skirt": True, "shoe": (24, 24, 28), "skin": (232, 190, 164), "hair": (34, 26, 22), "long_hair": True},
    ]
    for i, sp in enumerate(human_specs):
        build_human_archetype(i, sp)
    build_lotus_pavilion()
    build_tropical_tree()
    build_palm_tree()
    generate_pbr_textures()
    print("ALL 3D GLB MODELS & PBR TEXTURES BUILT SUCCESSFULLY!")
