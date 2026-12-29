#!/usr/bin/env python3
"""
Ultra-Sharp 2K PBR Texture & High-Poly Sculpted glTF 2.0 (.glb) Generator
Calibrated 1:1 from real-world 360° drone photography:
https://thamquan.ktxhcm.edu.vn/thamquan#flycam-khub-cotco (KTX Khu B DHQG-HCM)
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
        n_rings = len(rings)
        n_seg = len(rings[0])
        cols = n_seg + (1 if u_wrap else 0)
        grid = np.zeros((n_rings, cols, 3), dtype=np.float32)
        for i, ring in enumerate(rings):
            grid[i, :n_seg] = ring
            if u_wrap:
                grid[i, n_seg] = ring[0]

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
                n = np.cross(dv, du)
                ln = np.linalg.norm(n)
                if ln < 1e-6:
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
                self.idx.extend([ci, base + j, base + j + 1])

        if cap_top:
            ctr = grid[-1, :n_seg].mean(axis=0)
            ci = len(self.pos)
            self.pos.append(ctr.tolist())
            self.norm.append([0.0, 1.0, 0.0])
            self.uv.append([0.5 * (u0 + u1), v1])
            top_base = base + (n_rings - 1) * cols
            for j in range(n_seg):
                self.idx.extend([ci, top_base + j + 1, top_base + j])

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
            ring = [pts[i] + (math.cos(2.0 * math.pi * j / n_seg) * side + math.sin(2.0 * math.pi * j / n_seg) * binorm) * r for j in range(n_seg)]
            rings.append(np.array(ring, dtype=np.float32))
        self.add_loft(rings, u_wrap=True, cap_bottom=cap_ends, cap_top=cap_ends, v_range=v_range)


def write_glb(filepath, nodes_spec, materials_spec, images_png_bytes=None):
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
            accessors.append({"bufferView": bv_norm, "componentType": 5126, "count": len(norm_arr), "type": "VEC3"})
            acc_uv = len(accessors)
            accessors.append({"bufferView": bv_uv, "componentType": 5126, "count": len(uv_arr), "type": "VEC2"})
            acc_idx = len(accessors)
            accessors.append({"bufferView": bv_idx, "componentType": 5125, "count": len(idx_arr), "type": "SCALAR"})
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

    root_idx = len(gltf_nodes)
    gltf_nodes.append({"name": "Root", "children": root_children})
    while len(bin_chunks) % 4 != 0:
        bin_chunks.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "KTX_KhuB_CotCo_HD"},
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


def ellipse_ring(cx, y, cz, rx, rz, n_seg=18):
    return np.array([[cx + rx * math.cos(2.0 * math.pi * j / n_seg), y, cz + rz * math.sin(2.0 * math.pi * j / n_seg)] for j in range(n_seg)], dtype=np.float32)


# ============================================================
# 2. SCULPTED ARTICULATED 3D HUMANS (6 ARCHETYPES)
# ============================================================
def build_human_archetype(idx: int, spec: dict):
    h = spec["height"]
    s = h / 1.72
    female = spec["female"]
    skirt = spec.get("skirt", False)
    shorts = spec.get("shorts", False)
    backpack = spec.get("backpack", False)
    ponytail = spec.get("ponytail", False)
    long_hair = spec.get("long_hair", False)

    W, H = 512, 512
    img = Image.new("RGB", (W, H), (220, 180, 155))
    dr = ImageDraw.Draw(img)
    shirt_c = spec["shirt"]
    dr.rectangle([0, 0, W, 195], fill=shirt_c)
    if spec.get("stripes"):
        for sy in range(6, 192, 14):
            dr.rectangle([0, sy, W, sy + 5], fill=spec["stripes"])
        dr.rectangle([0, 174, W, 195], fill=spec["stripes"])
    elif spec.get("graphic_tee"):
        cx = 128
        for k in range(18):
            ang = k * 0.42
            rx = cx + int(math.cos(ang) * (10 + k * 1.4))
            ry = 110 + int(math.sin(ang) * (14 + k * 1.2))
            dr.ellipse([rx-8, ry-6, rx+8, ry+6], fill=(95, 102, 114))
        dr.ellipse([cx-18, 92, cx+18, 128], outline=(65, 72, 82), width=3)
    elif spec.get("jacket_zip"):
        dr.rectangle([124, 0, 132, 195], fill=(215, 220, 230))
        dr.line([(0, 175), (W, 175)], fill=(180, 30, 110), width=4)
    for fx in range(0, W, 16):
        dr.line([(fx, 0), (fx, 195)], fill=tuple(max(0, c - 10) for c in shirt_c), width=1)

    pants_c, shoe_c = spec["pants"], spec["shoe"]
    dr.rectangle([0, 195, W, 316], fill=pants_c)
    for px in range(0, W, 10):
        dr.line([(px, 195), (px, 316)], fill=tuple(max(0, c - 9) for c in pants_c), width=1)
    if shorts or skirt:
        dr.rectangle([0, 272, W, 318], fill=spec["skin"])
    dr.rectangle([0, 316, W, 348], fill=shoe_c)
    dr.rectangle([0, 340, W, 348], fill=(230, 232, 236))

    skin_c, hair_c = spec["skin"], spec["hair"]
    dr.rectangle([0, 348, W, 440], fill=skin_c)
    fx = 128
    dr.ellipse([fx - 26, 392, fx - 12, 400], fill=(42, 34, 30))
    dr.ellipse([fx + 12, 392, fx + 26, 400], fill=(42, 34, 30))
    dr.line([(fx - 28, 404), (fx - 10, 406)], fill=hair_c, width=3)
    dr.line([(fx + 10, 406), (fx + 28, 404)], fill=hair_c, width=3)
    dr.line([(fx, 382), (fx, 396)], fill=tuple(max(0, c - 24) for c in skin_c), width=3)
    dr.ellipse([fx - 12, 370, fx + 12, 377], fill=(195, 108, 108) if female else (175, 112, 102))
    dr.rectangle([0, 422, W, 440], fill=hair_c)
    dr.rectangle([225, 370, W, 440], fill=hair_c)
    dr.rectangle([0, 370, 35, 440], fill=hair_c)
    dr.rectangle([0, 440, 256, 512], fill=hair_c)
    bp_c = spec.get("backpack_col", (92, 66, 44))
    dr.rectangle([256, 440, W, 512], fill=bp_c)
    dr.rectangle([272, 468, 496, 480], fill=tuple(max(0, c - 25) for c in bp_c))
    png_bytes = pil_to_png_bytes(img.filter(ImageFilter.SMOOTH))

    ub = MeshBuilder()
    hip_rx = (0.175 if female else 0.168) * s
    waist_rx = (0.132 if female else 0.155) * s
    chest_rx = (0.168 if female else 0.205) * s
    sh_rx = (0.185 if female else 0.228) * s
    torso_st = [
        (0.84, hip_rx * 0.94, 0.105 * s, 0.0), (0.92, hip_rx, 0.115 * s, 0.0),
        (1.02, waist_rx, 0.098 * s, 0.0), (1.14, (waist_rx + chest_rx) * 0.5, 0.112 * s, 0.006 * s),
        (1.26, chest_rx, (0.128 if female else 0.118) * s, (0.018 if female else 0.008) * s),
        (1.36, sh_rx, 0.108 * s, 0.0), (1.42, sh_rx * 0.82, 0.088 * s, 0.0), (1.45, 0.068 * s, 0.064 * s, 0.0)
    ]
    ub.add_loft([ellipse_ring(0.0, y*s, cz, rx, rz, 20) for (y, rx, rz, cz) in torso_st], True, True, True, (0.02, 0.36))
    if skirt:
        ub.add_loft([ellipse_ring(0.0, y*s, 0.0, rx, rz, 20) for (y, rx, rz) in [(0.48, hip_rx*1.16, 0.132*s), (0.66, hip_rx*1.08, 0.122*s), (0.84, hip_rx*1.03, 0.116*s), (0.94, hip_rx*0.96, 0.108*s)]], True, False, True, (0.40, 0.52))
    ub.add_loft([ellipse_ring(0.0, y*s, 0.005*s, rx, rz, 14) for (y, rx, rz) in [(1.43, 0.056*s, 0.056*s), (1.48, 0.050*s, 0.050*s), (1.52, 0.054*s, 0.054*s)]], True, False, False, (0.69, 0.71))
    head_st = [
        (1.50, 0.042*s, 0.052*s, 0.014*s), (1.53, 0.068*s, 0.082*s, 0.015*s), (1.57, 0.082*s, 0.096*s, 0.012*s),
        (1.61, 0.088*s, 0.102*s, 0.008*s), (1.65, 0.088*s, 0.104*s, 0.004*s), (1.69, 0.078*s, 0.094*s, 0.0),
        (1.72, 0.050*s, 0.062*s, -0.002*s), (1.735, 0.010*s, 0.012*s, -0.002*s)
    ]
    ub.add_loft([ellipse_ring(0.0, y*s, cz, rx, rz, 20) for (y, rx, rz, cz) in head_st], True, True, True, (0.70, 0.85))
    if long_hair:
        ub.add_loft([ellipse_ring(0.0, y*s, cz, rx, rz, 16) for (y, rx, rz, cz) in [(1.26, 0.125*s, 0.055*s, -0.088*s), (1.40, 0.118*s, 0.068*s, -0.072*s), (1.54, 0.104*s, 0.088*s, -0.036*s), (1.65, 0.096*s, 0.106*s, -0.010*s), (1.725, 0.062*s, 0.072*s, -0.006*s)]], True, True, True, (0.88, 0.98), (0.05, 0.45))
    elif ponytail:
        ub.add_tube_along_curve([[0.0, 1.63*s, -0.10*s], [0.01*s, 1.56*s, -0.155*s], [0.015*s, 1.44*s, -0.175*s], [0.02*s, 1.32*s, -0.165*s], [0.02*s, 1.24*s, -0.150*s]], [0.024*s, 0.042*s, 0.038*s, 0.028*s, 0.010*s], 10, True, (0.88, 0.98))
    if backpack:
        ub.add_loft([ellipse_ring(0.0, y*s, cz, rx, rz, 14) for (y, rx, rz, cz) in [(1.02, 0.148*s, 0.072*s, -0.165*s), (1.12, 0.158*s, 0.084*s, -0.172*s), (1.26, 0.152*s, 0.082*s, -0.168*s), (1.37, 0.130*s, 0.066*s, -0.150*s), (1.41, 0.075*s, 0.038*s, -0.130*s)]], True, True, True, (0.88, 0.98), (0.55, 0.95))

    def build_leg():
        mb = MeshBuilder()
        st = [(-0.88, 0.048*s, 0.095*s, 0.038*s), (-0.82, 0.046*s, 0.088*s, 0.030*s), (-0.77, 0.038*s, 0.042*s, 0.0), (-0.56, 0.054*s, 0.056*s, -0.008*s), (-0.42, 0.052*s, 0.054*s, 0.004*s), (-0.20, 0.070*s, 0.074*s, 0.0), (0.0, 0.082*s, 0.084*s, 0.0)]
        mb.add_loft([ellipse_ring(0.0, y*s, cz, rx, rz, 14) for (y, rx, rz, cz) in st], True, True, True, (0.67, 0.40))
        return mb

    def build_arm(side_sign):
        mb = MeshBuilder()
        slv = -0.52 if spec.get("long_sleeve") else -0.22
        mb.add_loft([ellipse_ring(cx, y*s, cz, rx, rz, 12) for (y, cx, rx, rz, cz) in [(slv, side_sign*0.025*s, 0.044*s, 0.044*s, 0.01*s), (slv*0.5, side_sign*0.015*s, 0.048*s, 0.048*s, 0.0), (0.0, 0.0, 0.055*s, 0.055*s, 0.0)]], True, True, True, (0.05, 0.25))
        mb.add_loft([ellipse_ring(cx, y*s, cz, rx, rz, 12) for (y, cx, rx, rz, cz) in [(-0.62, side_sign*0.028*s, 0.024*s, 0.036*s, 0.045*s), (-0.54, side_sign*0.028*s, 0.028*s, 0.038*s, 0.038*s), (-0.50, side_sign*0.028*s, 0.026*s, 0.028*s, 0.032*s), (-0.34, side_sign*0.030*s, 0.038*s, 0.040*s, 0.012*s), (slv+0.02, side_sign*0.025*s, 0.040*s, 0.040*s, 0.008*s)]], True, True, True, (0.71, 0.76))
        return mb

    nodes = [
        {"name": "UpperBody", "primitives": [(ub, 0)]},
        {"name": "LeftLeg",  "translation": [ 0.095*s, 0.88*s, 0.0], "primitives": [(build_leg(), 0)]},
        {"name": "RightLeg", "translation": [-0.095*s, 0.88*s, 0.0], "primitives": [(build_leg(), 0)]},
        {"name": "LeftArm",  "translation": [ (sh_rx + 0.025*s), 1.38*s, 0.0], "primitives": [(build_arm(1), 0)]},
        {"name": "RightArm", "translation": [-(sh_rx + 0.025*s), 1.38*s, 0.0], "primitives": [(build_arm(-1), 0)]},
    ]
    mats = [{"name": f"HumanMat_{idx}", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.02, "roughnessFactor": 0.76}}]
    write_glb(os.path.join(MOD_DIR, f"human_{idx}.glb"), nodes, mats, [png_bytes])


# ============================================================
# 3. GLOWING LOTUS PAVILION (.glb) (for optional Night LED mode)
# ============================================================
def build_lotus_pavilion():
    petal_mb, rib_mb, cyan_arch_mb, orb_mb = MeshBuilder(), MeshBuilder(), MeshBuilder(), MeshBuilder()
    img = Image.new("RGB", (256, 256), (255, 255, 255))
    dr = ImageDraw.Draw(img)
    for y in range(256):
        v = y / 255.0
        dr.line([(0, y), (255, y)], fill=(255, int(245*(1.0 - v*0.72)), int(252*(1.0 - v*0.14))))
    for u in (0.18, 0.35, 0.50, 0.65, 0.82):
        dr.line([(128, 0), (int(u*255), 255)], fill=(235, 70, 195), width=2)
    dr.rectangle([0, 0, 10, 255], fill=(165, 25, 130))
    dr.rectangle([245, 0, 255, 255], fill=(165, 25, 130))
    petal_png = pil_to_png_bytes(img)

    cyan_arch_mb.add_tube_along_curve([[0.0, y, 0.0] for y in np.linspace(0.0, 2.8, 8)], [0.42, 0.34, 0.28, 0.25, 0.28, 0.36, 0.50, 0.65], 14)
    for tier in [{"n": 10, "r_len": 4.4, "h_tip": 6.4, "w_max": 1.45, "phase": 0.0, "y0": 2.3}, {"n": 12, "r_len": 7.6, "h_tip": 5.3, "w_max": 1.85, "phase": 0.26, "y0": 2.0}]:
        for k in range(tier["n"]):
            ang = tier["phase"] + 2.0 * math.pi * k / tier["n"]
            ca, sa = math.cos(ang), math.sin(ang)
            tx, tz = -sa, ca
            n_u, n_v = 7, 10
            grid = np.zeros((n_v, n_u, 3), dtype=np.float32)
            for iv in range(n_v):
                vf = iv / (n_v - 1)
                rad = 0.45 + tier["r_len"] * (vf ** 1.08)
                yy = tier["y0"] + (tier["h_tip"] - tier["y0"]) * math.sin(vf * math.pi * 0.56) + 0.55 * math.sin(vf * math.pi)
                half_w = tier["w_max"] * math.sin(vf * math.pi) ** 0.72
                for iu in range(n_u):
                    uf = (iu / (n_u - 1)) * 2.0 - 1.0
                    cup = (1.0 - uf*uf) * 0.42 * math.sin(vf * math.pi)
                    grid[iv, iu] = [ca*rad + tx*(uf*half_w), yy - cup, sa*rad + tz*(uf*half_w)]
            for iv in range(n_v - 1):
                for iu in range(n_u - 1):
                    petal_mb.add_quad(grid[iv, iu], grid[iv, iu+1], grid[iv+1, iu+1], grid[iv+1, iu], (iu/(n_u-1), iv/(n_v-1)), ((iu+1)/(n_u-1), iv/(n_v-1)), ((iu+1)/(n_u-1), (iv+1)/(n_v-1)), (iu/(n_u-1), (iv+1)/(n_v-1)), True)
            rib_mb.add_tube_along_curve(grid[:, 0], [0.045]*n_v, 6, False)
            rib_mb.add_tube_along_curve(grid[:, -1], [0.045]*n_v, 6, False)
    for k in range(16):
        ang = 2.0 * math.pi * k / 16.0
        ca, sa = math.cos(ang), math.sin(ang)
        h_top = 8.4 + 1.1 * math.sin(k * 1.9)
        pts = [[ca*(4.6 + 5.2*((i/11.0)**1.35)), (i/11.0)*h_top, sa*(4.6 + 5.2*((i/11.0)**1.35))] for i in range(12)]
        cyan_arch_mb.add_tube_along_curve(pts, [0.075*(1.0 - 0.35*(i/11.0)) for i in range(12)], 8)
        tip = pts[-1]
        orb_mb.add_loft([ellipse_ring(tip[0], tip[1]+dy, tip[2], r, r, 8) for (dy, r) in [(-0.14, 0.03), (-0.07, 0.12), (0.0, 0.15), (0.07, 0.12), (0.14, 0.03)]], True, True, True)
    cyan_arch_mb.add_tube_along_curve([[8.2*math.cos(2*math.pi*i/48), 6.2, 8.2*math.sin(2*math.pi*i/48)] for i in range(49)], [0.08]*49, 8, False)

    mats = [
        {"name": "LotusPetalGlow", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.05, "roughnessFactor": 0.25}, "emissiveTexture": {"index": 0}, "emissiveFactor": [1.0, 0.85, 0.96], "doubleSided": True},
        {"name": "LotusSteelRib", "pbrMetallicRoughness": {"baseColorFactor": [0.22, 0.06, 0.20, 1.0], "metallicFactor": 0.7, "roughnessFactor": 0.3}},
        {"name": "CyanLightArch", "pbrMetallicRoughness": {"baseColorFactor": [0.85, 1.0, 0.98, 1.0], "metallicFactor": 0.1, "roughnessFactor": 0.15}, "emissiveFactor": [0.65, 1.0, 0.96]},
        {"name": "TipLedOrb", "pbrMetallicRoughness": {"baseColorFactor": [1.0, 0.55, 0.85, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.1}, "emissiveFactor": [1.0, 0.45, 0.85]}
    ]
    write_glb(os.path.join(MOD_DIR, "lotus_pavilion.glb"), [{"name": "LotusPavilion", "primitives": [(petal_mb, 0), (rib_mb, 1), (cyan_arch_mb, 2), (orb_mb, 3)]}], mats, [petal_png])


# ============================================================
# 4. LUSH BROAD-CANOPY TROPICAL TREE, FLAME TREE (PHƯỢNG VĨ) & TRIMMED SHRUB
# ============================================================
def make_botanical_foliage_png(blossom_mode=False):
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    dr.line([(128, 252), (128, 32)], fill=(62, 48, 30, 255), width=5)
    rng = np.random.default_rng(77 if blossom_mode else 42)
    for k in range(34):
        t = 0.10 + 0.84 * (k / 33.0)
        by = int(248 - t * 212)
        side = -1 if (k % 2 == 0) else 1
        ang = side * (0.42 + 0.62 * rng.random()) - math.pi * 0.5
        llen = 44 + int(36 * math.sin(t * math.pi))
        lwid = 18 + int(10 * rng.random())
        ex = 128 + int(math.cos(ang) * llen)
        ey = by + int(math.sin(ang) * llen)
        mx, my = (128 + ex) // 2, (by + ey) // 2
        nx, ny = -int(math.sin(ang) * lwid), int(math.cos(ang) * lwid)
        if blossom_mode and rng.random() < 0.48:
            # Vibrant Vietnamese Royal Poinciana (Phượng Vĩ) red-orange blossoms seen in #flycam-khub-cotco!
            col = (int(215 + 35 * rng.random()), int(62 + 48 * rng.random()), int(22 + 18 * rng.random()), 255)
        else:
            # Rich sunlit tropical Saigon leaf green (matching final_step_70.png!)
            col = (int(34 + 34 * rng.random()), int(102 + 56 * rng.random()), int(24 + 22 * rng.random()), 255)
        dr.polygon([(128, by), (mx + nx, my + ny), (ex, ey), (mx - nx, my - ny)], fill=col)
    return pil_to_png_bytes(img)


def build_broad_tree(filename, blossom=False, seed=108):
    trunk_mb, foliage_mb = MeshBuilder(), MeshBuilder()
    leaf_png = make_botanical_foliage_png(blossom)
    # Sturdy flared tropical shade tree trunk
    trunk_mb.add_tube_along_curve([[0.0, 0.0, 0.0], [0.05, 1.3, 0.03], [-0.04, 2.7, 0.06], [0.02, 3.8, 0.02]], [0.36, 0.25, 0.21, 0.17], 10)
    rng = np.random.default_rng(seed)
    for b in range(7):
        ang = b * (2 * math.pi / 7.0) + 0.22 * rng.random()
        ca, sa = math.cos(ang), math.sin(ang)
        r_end = 2.8 + 1.1 * rng.random()
        y_end = 5.4 + 1.6 * rng.random()
        trunk_mb.add_tube_along_curve([[0.02, 3.4, 0.02], [ca*r_end*0.48, 4.5, sa*r_end*0.48], [ca*r_end, y_end, sa*r_end]], [0.15, 0.09, 0.04], 7)
        # Dense umbrella canopy of crossed botanical leaf cards (looks super lush from BOTH flycam & eye-level!)
        for sub in range(9):
            cx = ca * r_end * (0.35 + 0.82 * rng.random()) + (rng.random() - 0.5) * 1.6
            cz = sa * r_end * (0.35 + 0.82 * rng.random()) + (rng.random() - 0.5) * 1.6
            cy = y_end - 0.7 + 2.0 * rng.random()
            sz = 1.85 + 0.75 * rng.random()
            a2 = rng.random() * math.pi
            dx, dz = math.cos(a2) * sz, math.sin(a2) * sz
            foliage_mb.add_quad([cx-dx, cy-sz*0.42, cz-dz], [cx+dx, cy-sz*0.42, cz+dz], [cx+dx, cy+sz*0.92, cz+dz], [cx-dx, cy+sz*0.92, cz-dz], double_sided=True)
            foliage_mb.add_quad([cx+dz, cy-sz*0.42, cz-dx], [cx-dz, cy-sz*0.42, cz+dx], [cx-dz, cy+sz*0.92, cz+dx], [cx+dz, cy+sz*0.92, cz-dx], double_sided=True)
            # Horizontal top umbrella card so flycam top-down view looks lush & full!
            foliage_mb.add_quad([cx-sz*0.85, cy+sz*0.32, cz-sz*0.85], [cx+sz*0.85, cy+sz*0.32, cz-sz*0.85], [cx+sz*0.85, cy+sz*0.38, cz+sz*0.85], [cx-sz*0.85, cy+sz*0.38, cz+sz*0.85], double_sided=True)

    mats = [
        {"name": "TreeBark", "pbrMetallicRoughness": {"baseColorFactor": [0.28, 0.22, 0.17, 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.92}},
        {"name": "TropicalLeaf", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.78}, "alphaMode": "MASK", "alphaCutoff": 0.42, "doubleSided": True}
    ]
    write_glb(os.path.join(MOD_DIR, filename), [{"name": "Tree", "primitives": [(trunk_mb, 0), (foliage_mb, 1)]}], mats, [leaf_png])


def build_ornamental_shrub():
    """Sculpted rounded dark-green trimmed park shrub (for the 4x5 quincunx clusters in Cong Vien Cot Co!)."""
    mb = MeshBuilder()
    rng = np.random.default_rng(303)
    rings = []
    for i in range(9):
        f = i / 8.0
        y = 0.05 + f * 0.95
        r = 0.85 * math.sin(max(0.06, f * math.pi * 0.96)) ** 0.72
        pts = []
        for j in range(16):
            a = 2.0 * math.pi * j / 16.0
            jit = 0.92 + 0.16 * math.sin(a * 5.0 + i * 1.7)
            pts.append([math.cos(a) * r * jit, y, math.sin(a) * r * jit])
        rings.append(np.array(pts, dtype=np.float32))
    mb.add_loft(rings, True, True, True)
    # Leaf texture for shrub
    img = Image.new("RGB", (256, 256), (34, 96, 36))
    arr = np.asarray(img, dtype=np.float32) + rng.normal(0, 14.0, (256, 256, 3))
    png = pil_to_png_bytes(Image.fromarray(np.clip(arr, 12, 165).astype(np.uint8)))
    mats = [{"name": "TrimmedShrub", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.88}}]
    write_glb(os.path.join(MOD_DIR, "ornamental_shrub.glb"), [{"name": "Shrub", "primitives": [(mb, 0)]}], mats, [png])


# ============================================================
# 5. ULTRA-SHARP 2K PBR TEXTURES CALIBRATED TO #flycam-khub-cotco
# ============================================================
def generate_pbr_textures():
    rng = np.random.default_rng(2026)

    # 1. CONG VIEN COT CO CENTRAL CIRCULAR PLAZA (2048x2048 UV Map!)
    # Covers 50m x 50m centered at Cot Co plaza (radius 25m):
    # - Center R=0..2.7m: Charcoal-slate flagpole pedestal pad
    # - Inner Disc R=2.7..11.2m: Pinkish-beige / pale terracotta-cream radial/concentric tile platform + dark border ring
    # - Inner Lawn Ring R=11.2..19.2m: Manicured vibrant green circular lawn split into 4 quadrants by 4 axial stone walkways!
    # - Outer Circular Ring Path R=19.2..22.8m: Crisp light beige-grey interlocking paver walkway!
    CP = 2048
    img = Image.new("RGB", (CP, CP), (96, 134, 62))  # outer lawn blend
    dr = ImageDraw.Draw(img)
    c = CP // 2
    px_per_m = CP / 50.0  # 1m = 40.96 px

    # Outer beige-grey circular ring walkway (R = 22.8m)
    r_out = int(22.8 * px_per_m)
    dr.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], fill=(214, 210, 200), outline=(142, 140, 134), width=5)
    # Subtle concentric paver rings on outer path
    for rm in (20.2, 21.1, 22.0):
        rr = int(rm * px_per_m)
        dr.ellipse([c - rr, c - rr, c + rr, c + rr], outline=(186, 182, 174), width=2)

    # Manicured vibrant-green 4-quadrant lawn ring (R = 19.2m)
    r_lawn = int(19.2 * px_per_m)
    dr.ellipse([c - r_lawn, c - r_lawn, c + r_lawn, c + r_lawn], fill=(74, 138, 48), outline=(150, 148, 140), width=4)

    # 4 Primary Axial Light-Beige Stone Walkways (width = 4.6m) cutting clean 4 symmetrical quadrants!
    w_half = int(2.3 * px_per_m)
    dr.rectangle([c - w_half, 0, c + w_half, CP], fill=(216, 212, 202), outline=(156, 152, 144), width=3)
    dr.rectangle([0, c - w_half, CP, c + w_half], fill=(216, 212, 202), outline=(156, 152, 144), width=3)
    # Crisp interlocking paver joints along axial walkways
    step_p = int(0.85 * px_per_m)
    for p in range(0, CP, step_p):
        dr.line([(c - w_half, p), (c + w_half, p)], fill=(184, 180, 172), width=2)
        dr.line([(p, c - w_half), (p, c + w_half)], fill=(184, 180, 172), width=2)

    # Inner Circular Pinkish-Beige / Pale Terracotta-Cream Paved Disc (R = 11.4m)
    r_disc = int(11.4 * px_per_m)
    dr.ellipse([c - r_disc, c - r_disc, c + r_disc, c + r_disc], fill=(224, 204, 192), outline=(146, 128, 120), width=6)
    # Thin darker decorative border ring near outer edge (R = 10.4m)
    r_bdr = int(10.35 * px_per_m)
    dr.ellipse([c - r_bdr, c - r_bdr, c + r_bdr, c + r_bdr], outline=(138, 118, 110), width=9)
    # Radial & concentric subtle tile joints inside inner disc
    for rm in (4.5, 6.4, 8.3, 9.8):
        rr = int(rm * px_per_m)
        dr.ellipse([c - rr, c - rr, c + rr, c + rr], outline=(196, 176, 165), width=2)
    for k in range(24):
        ang = k * math.pi / 12.0
        dr.line([(c + int(math.cos(ang)*2.7*px_per_m), c + int(math.sin(ang)*2.7*px_per_m)),
                 (c + int(math.cos(ang)*11.3*px_per_m), c + int(math.sin(ang)*11.3*px_per_m))], fill=(196, 176, 165), width=2)

    # Center Dark Charcoal-Grey / Slate-Blue Flagpole Pedestal Ring (R = 2.75m)
    r_ped = int(2.75 * px_per_m)
    dr.ellipse([c - r_ped, c - r_ped, c + r_ped, c + r_ped], fill=(64, 72, 84), outline=(44, 50, 60), width=5)

    # Subtle realistic micro-grain across paving & lawn
    arr = np.asarray(img, dtype=np.float32) + rng.normal(0, 4.0, (CP, CP, 3))
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "cotco_plaza_albedo.png"))

    # 2. CEREMONIAL 5-POINTED WHITE STAR FORECOURT PLAZA (1024x1024 UV Map!)
    # Matches exact BE-side coral-pink terracotta forecourt with white circle + 5-pointed white star on dark-green turf!
    SP = 1024
    s_img = Image.new("RGB", (SP, SP), (214, 152, 136))  # warm coral-pink terracotta pavers
    sdr = ImageDraw.Draw(s_img)
    # Crisp terracotta tile grid
    for g in range(0, SP, 32):
        sdr.line([(g, 0), (g, SP)], fill=(192, 132, 118), width=2)
        sdr.line([(0, g), (SP, g)], fill=(192, 132, 118), width=2)
    sc = SP // 2
    # Large crisp white paved circle (R = 390px)
    sdr.ellipse([sc - 395, sc - 395, sc + 395, sc + 395], fill=(238, 236, 232), outline=(170, 164, 158), width=6)
    # Dark-green circular turf bed inside white ring (R = 318px)
    sdr.ellipse([sc - 318, sc - 318, sc + 318, sc + 318], fill=(46, 98, 44), outline=(188, 186, 180), width=4)
    # Crisp 5-Pointed White Architectural Star enclosing the dark-granite monument stele!
    star_pts = []
    for k in range(10):
        ang = -math.pi * 0.5 + k * math.pi / 5.0
        rr = 312 if (k % 2 == 0) else 124
        star_pts.append((sc + int(math.cos(ang) * rr), sc + int(math.sin(ang) * rr)))
    sdr.polygon(star_pts, fill=(242, 240, 236), outline=(185, 182, 176))
    # Central dark-granite stele base
    sdr.ellipse([sc - 54, sc - 54, sc + 54, sc + 54], fill=(42, 46, 54), outline=(215, 212, 206), width=4)
    s_arr = np.asarray(s_img, dtype=np.float32) + rng.normal(0, 3.5, (SP, SP, 3))
    Image.fromarray(np.clip(s_arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "star_plaza_albedo.png"))

    # 3. ULTRA-SHARP 2048x2048 KTX DORMITORY FACADE (DAY ALBEDO + NIGHT WINDOW EMISSION!)
    # Neutral crisp white/light-grey architectural louvers, deep balcony shadow alcoves, crisp horizontal slabs,
    # metallic railings & realistic window mullions — gets tinted per cluster (white, cyan, cream, coral, pale-blue) in Godot!
    DW, DH = 2048, 2048
    d_alb = Image.new("RGB", (DW, DH), (236, 238, 242))
    d_emi = Image.new("RGB", (DW, DH), (0, 0, 0))
    da, de = ImageDraw.Draw(d_alb), ImageDraw.Draw(d_emi)
    cols_n, rows_n = 8, 12
    cw, ch = DW // cols_n, DH // rows_n
    for r in range(rows_n):
        y0 = r * ch
        # Crisp bright concrete floor slab + soft underside AO shadow
        da.rectangle([0, y0, DW, y0 + 22], fill=(246, 248, 250))
        da.rectangle([0, y0 + 22, DW, y0 + 34], fill=(168, 174, 184))
        for c_i in range(cols_n):
            x0 = c_i * cw
            # Vertical structural pilaster columns
            da.rectangle([x0, y0, x0 + 22, y0 + ch], fill=(238, 240, 244))
            da.rectangle([x0 + cw - 22, y0, x0 + cw, y0 + ch], fill=(238, 240, 244))
            # Deep recessed shadowed balcony loggia
            bx0, by0, bx1, by1 = x0 + 22, y0 + 30, x0 + cw - 22, y0 + ch - 4
            da.rectangle([bx0, by0, bx1, by1], fill=(116, 124, 136))
            # Upper glass window bay inside loggia
            wx0, wy0, wx1, wy1 = bx0 + 12, by0 + 8, bx1 - 12, by0 + int((by1 - by0) * 0.56)
            da.rectangle([wx0, wy0, wx1, wy1], fill=(64, 86, 112))
            # Crisp white aluminum mullions
            mx = (wx0 + wx1) // 2
            da.rectangle([mx - 3, wy0, mx + 3, wy1], fill=(218, 224, 230))
            da.rectangle([wx0, wy0, wx1, wy0 + 4], fill=(210, 216, 224))
            # Balcony parapet / louvered railing bars (lower 42%)
            ry0 = by0 + int((by1 - by0) * 0.58)
            da.rectangle([bx0, ry0, bx1, ry0 + 6], fill=(224, 228, 234))
            for bar_x in range(bx0 + 14, bx1 - 8, 18):
                da.rectangle([bar_x, ry0 + 6, bar_x + 4, by1], fill=(186, 192, 200))
            # Night window emission (warm golden + cool student study lights)
            p = rng.random()
            if p < 0.44:
                lit = (255, 224, 154) if p < 0.30 else (220, 238, 255)
                de.rectangle([wx0 + 4, wy0 + 4, mx - 4, wy1 - 4], fill=lit)
                de.rectangle([mx + 4, wy0 + 4, wx1 - 4, wy1 - 4], fill=lit)
    d_alb.save(os.path.join(TEX_DIR, "dorm_day_albedo.png"))
    d_emi.save(os.path.join(TEX_DIR, "dorm_night_emission.png"))

    # 4. MOTTLED REAL-WORLD KTX GRASS & SANDY PATCHES (1024x1024, matches final_step_70.png!)
    GS = 1024
    lo1 = np.asarray(Image.fromarray((rng.uniform(0, 255, (14, 14))).astype(np.uint8)).resize((GS, GS), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
    md1 = np.asarray(Image.fromarray((rng.uniform(0, 255, (48, 48))).astype(np.uint8)).resize((GS, GS), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
    hi1 = rng.normal(0, 0.06, (GS, GS))
    f_sand = np.clip((lo1 * 0.65 + md1 * 0.35 - 0.52) / 0.28, 0.0, 1.0)
    # Real park grass (vibrant green with subtle warm sandy earth patches like final_step_70.png!)
    g_col = np.stack([78 + 38 * md1, 134 + 44 * md1, 52 + 24 * md1], axis=-1)
    s_col = np.stack([166 + 22 * md1, 152 + 20 * md1, 122 + 18 * md1], axis=-1)
    park_g = np.clip(g_col * (1.0 - f_sand[:, :, None] * 0.55) + s_col * (f_sand[:, :, None] * 0.55) + hi1[:, :, None] * 120.0, 20, 235).astype(np.uint8)
    Image.fromarray(park_g).save(os.path.join(TEX_DIR, "grass_park_albedo.png"))
    # Central athletic field (more worn sandy earth patches matching the top of final_step_70.png!)
    f_field = np.clip((lo1 * 0.60 + md1 * 0.40 - 0.38) / 0.30, 0.0, 1.0)
    field_g = np.clip(g_col * (1.0 - f_field[:, :, None] * 0.82) + s_col * (f_field[:, :, None] * 0.82) + hi1[:, :, None] * 130.0, 20, 235).astype(np.uint8)
    Image.fromarray(field_g).save(os.path.join(TEX_DIR, "grass_field_albedo.png"))

    # 5. CRISP MATTE-GREY ASPHALT + SUBTLE SMOOTH PUDDLE ROUGHNESS (Matches final_step_70.png + Xcons Blue-Hour!)
    AS = 512
    p_lo = np.asarray(Image.fromarray((rng.uniform(0, 255, (16, 16))).astype(np.uint8)).resize((AS, AS), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
    p_md = np.asarray(Image.fromarray((rng.uniform(0, 255, (48, 48))).astype(np.uint8)).resize((AS, AS), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
    pf = p_lo * 0.65 + p_md * 0.35
    fine = rng.normal(0, 3.0, (AS, AS))
    pmask = np.clip((pf - 0.60) / 0.16, 0.0, 1.0)
    base_a = 88.0 - 12.0 * pmask + fine  # authentic medium-dark grey asphalt from final_step_70.png!
    as_alb = np.clip(np.stack([base_a, base_a + 2.0, base_a + 5.0], axis=-1), 46, 118).astype(np.uint8)
    as_rough = np.clip((0.86 * (1.0 - pmask) + 0.22 * pmask) * 255.0, 40, 235).astype(np.uint8)
    bump_img = Image.fromarray(np.clip(128.0 + fine * 3.5, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=1.3))
    bump = np.asarray(bump_img, dtype=np.float32) * (1.0 - pmask)
    gx = (np.roll(bump, -1, axis=1) - np.roll(bump, 1, axis=1)) * 0.010
    gy = (np.roll(bump, -1, axis=0) - np.roll(bump, 1, axis=0)) * 0.010
    nz = np.ones_like(gx)
    ln = np.sqrt(gx*gx + gy*gy + nz*nz)
    as_nm = np.stack([(-gx/ln)*0.5+0.5, (-gy/ln)*0.5+0.5, (nz/ln)*0.5+0.5], axis=-1)
    Image.fromarray(as_alb).save(os.path.join(TEX_DIR, "asphalt_albedo.png"))
    Image.fromarray(as_rough).save(os.path.join(TEX_DIR, "asphalt_rough.png"))
    Image.fromarray((as_nm * 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "asphalt_normal.png"))

    # 6. LIGHT BEIGE-GREY INTERLOCKING SIDEWALK / WALKWAY PAVERS (512x512, matches final_step_70.png!)
    PW = 512
    p_img = Image.new("RGB", (PW, PW), (214, 210, 200))
    pdr = ImageDraw.Draw(p_img)
    for r in range(8):
        for c_i in range(8):
            x0, y0 = c_i * 64, r * 64
            v = int(204 + 16 * rng.random())
            pdr.rectangle([x0 + 2, y0 + 2, x0 + 61, y0 + 61], fill=(v + 2, v, v - 8), outline=(176, 172, 164), width=2)
    p_img.save(os.path.join(TEX_DIR, "sidewalk_paver_albedo.png"))

    # 7. GLOSSY BRIDGE TILES (for optional Night LED Lotus Bridge)
    S = 1024
    alb = np.full((S, S, 3), [36, 56, 68], dtype=np.float32)
    rough = np.full((S, S), 48, dtype=np.float32)
    hmap = np.full((S, S), 200, dtype=np.float32)
    step = S // 4
    for r in range(4):
        for c_i in range(4):
            y0, y1, x0, x1 = r*step, (r+1)*step, c_i*step, (c_i+1)*step
            alb[y0:y1, x0:x1] *= (0.90 + 0.18 * rng.random())
            for sl in ((slice(y0, y0+7), slice(x0, x1)), (slice(y1-7, y1), slice(x0, x1)), (slice(y0, y1), slice(x0, x0+7)), (slice(y0, y1), slice(x1-7, x1))):
                alb[sl] = [18, 30, 38]; rough[sl] = 210; hmap[sl] = 40
    alb = np.clip(alb + rng.normal(0, 3.0, (S, S))[:, :, None], 0, 255).astype(np.uint8)
    gx = (np.roll(hmap, -1, axis=1) - np.roll(hmap, 1, axis=1)) * 0.025
    gy = (np.roll(hmap, -1, axis=0) - np.roll(hmap, 1, axis=0)) * 0.025
    nz = np.ones_like(gx); ln = np.sqrt(gx*gx + gy*gy + nz*nz)
    nmap = np.stack([(-gx/ln)*0.5+0.5, (-gy/ln)*0.5+0.5, (nz/ln)*0.5+0.5], axis=-1)
    Image.fromarray(alb).save(os.path.join(TEX_DIR, "bridge_tile_albedo.png"))
    Image.fromarray(rough.astype(np.uint8)).save(os.path.join(TEX_DIR, "bridge_tile_rough.png"))
    Image.fromarray((nmap * 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "bridge_tile_normal.png"))

    # 8. CONG CHINH KTX KHU B MONUMENT SIGNBOARD (2048x512!)
    GW, GH = 2048, 512
    g_alb = Image.new("RGB", (GW, GH), (94, 52, 42))  # warm reddish-brown polished granite wall
    g_emi = Image.new("RGB", (GW, GH), (0, 0, 0))
    ga_arr = np.asarray(g_alb, dtype=np.float32) + rng.normal(0, 6.0, (GH, GW, 3))
    g_alb = Image.fromarray(np.clip(ga_arr, 0, 255).astype(np.uint8))
    ga, ge = ImageDraw.Draw(g_alb), ImageDraw.Draw(g_emi)
    fpath = next((p for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"] if os.path.exists(p)), None)
    f_big = ImageFont.truetype(fpath, 118) if fpath else ImageFont.load_default()
    f_sub = ImageFont.truetype(fpath, 52) if fpath else ImageFont.load_default()
    ga.rectangle([40, 28, GW-40, 42], fill=(248, 206, 84)); ge.rectangle([40, 28, GW-40, 42], fill=(255, 200, 64))
    ga.rectangle([40, GH-42, GW-40, GH-28], fill=(248, 206, 84)); ge.rectangle([40, GH-42, GW-40, GH-28], fill=(255, 200, 64))
    t1, t2 = "KÝ TÚC XÁ KHU B", "ĐẠI HỌC QUỐC GIA TP. HỒ CHÍ MINH"
    bb1, bb2 = ga.textbbox((0, 0), t1, font=f_big), ga.textbbox((0, 0), t2, font=f_sub)
    x1, x2 = (GW - (bb1[2] - bb1[0])) // 2, (GW - (bb2[2] - bb2[0])) // 2
    ga.text((x1, 118), t1, font=f_big, fill=(255, 218, 92)); ge.text((x1, 118), t1, font=f_big, fill=(255, 208, 72))
    ga.text((x2, 305), t2, font=f_sub, fill=(240, 245, 255)); ge.text((x2, 305), t2, font=f_sub, fill=(140, 220, 255))
    g_alb.save(os.path.join(TEX_DIR, "gate_sign_albedo.png"))
    g_emi.save(os.path.join(TEX_DIR, "gate_sign_emission.png"))

    # 9. GIANT STAGE LED SCREEN — ĐHQG-HCM CONCERT BACKDROP (2048x768 Albedo + Emission!)
    LW, LH = 2048, 768
    l_img = Image.new("RGB", (LW, LH), (8, 22, 86))
    ldr = ImageDraw.Draw(l_img)
    # Deep royal-blue to electric-cyan radial concert glow
    yy, xx = np.mgrid[0:LH, 0:LW]
    dx = (xx - LW * 0.5) / (LW * 0.45)
    dy = (yy - LH * 0.48) / (LH * 0.55)
    rad = np.sqrt(dx * dx + dy * dy)
    glow = np.clip(1.0 - rad, 0.0, 1.0) ** 1.4
    bg = np.zeros((LH, LW, 3), dtype=np.float32)
    bg[:, :, 0] = 10 + 36 * glow
    bg[:, :, 1] = 24 + 145 * glow
    bg[:, :, 2] = 95 + 160 * glow
    # Light-burst rays & twinkling concert stars
    for k in range(28):
        ang = k * (math.pi * 2.0 / 28.0)
        ex = int(LW * 0.5 + math.cos(ang) * 1150)
        ey = int(LH * 0.48 + math.sin(ang) * 520)
        tmp = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8))
        tdr = ImageDraw.Draw(tmp)
        tdr.line([(LW // 2, LH // 2), (ex, ey)], fill=(90, 185, 255), width=3)
        bg = np.asarray(tmp, dtype=np.float32) * 0.15 + bg * 0.85
    l_img = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8))
    ldr = ImageDraw.Draw(l_img)
    for k in range(180):
        sx = int(rng.uniform(40, LW - 40))
        sy = int(rng.uniform(30, LH - 30))
        sr = int(rng.uniform(1, 4))
        ldr.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=(215, 240, 255))
    # Official stylized V-wing ĐHQG-HCM emblem centered above title!
    cx = LW // 2
    for i_s in range(5):
        ox = -140 + i_s * 26
        ldr.polygon([(cx + ox, 110), (cx + ox + 16, 110), (cx + ox + 112, 340), (cx + ox + 96, 340)], fill=(115, 225, 255))
    for i_h in range(5):
        hy = 128 + i_h * 42
        ldr.polygon([(cx + 12 + i_h * 12, hy), (cx + 188 - i_h * 10, hy), (cx + 180 - i_h * 10, hy + 24), (cx + 4 + i_h * 12, hy + 24)], fill=(235, 245, 255))
    f_led1 = ImageFont.truetype(fpath, 104) if fpath else ImageFont.load_default()
    f_led2 = ImageFont.truetype(fpath, 44) if fpath else ImageFont.load_default()
    lt1 = "ĐHQG-HCM"
    lt2 = "KÝ TÚC XÁ KHU B · SÂN KHẤU ĐA NĂNG & SỰ KIỆN"
    lb1 = ldr.textbbox((0, 0), lt1, font=f_led1)
    lb2 = ldr.textbbox((0, 0), lt2, font=f_led2)
    ldr.text(((LW - (lb1[2] - lb1[0])) // 2, 405), lt1, font=f_led1, fill=(255, 255, 255))
    ldr.text(((LW - (lb2[2] - lb2[0])) // 2, 548), lt2, font=f_led2, fill=(165, 232, 255))
    # Subtle magenta/cyan LED border frame
    ldr.rectangle([16, 16, LW - 16, LH - 16], outline=(110, 220, 255), width=8)
    l_img.save(os.path.join(TEX_DIR, "stage_led_albedo.png"))
    l_img.save(os.path.join(TEX_DIR, "stage_led_emission.png"))

    # 10. KTX & ĐTĐH MONUMENTAL LOGO SIGN (1024x1024 — matches san_khau_quang_truong_dem!)
    MW, MH = 1024, 1024
    m_img = Image.new("RGB", (MW, MH), (242, 244, 248))
    mdr = ImageDraw.Draw(m_img)
    mcx = MW // 2
    # Blue/cyan V-wing emblem on upper 60%
    for i_s in range(5):
        ox = -310 + i_s * 54
        mdr.polygon([(mcx + ox, 110), (mcx + ox + 36, 110), (mcx + ox + 215, 560), (mcx + ox + 178, 560)], fill=(46, 165, 232))
    for i_h in range(5):
        hy = 135 + i_h * 84
        mdr.polygon([(mcx - 10 + i_h * 22, hy), (mcx + 345 - i_h * 16, hy), (mcx + 332 - i_h * 16, hy + 52), (mcx - 24 + i_h * 22, hy + 52)], fill=(38, 66, 148))
    f_mon = ImageFont.truetype(fpath, 126) if fpath else ImageFont.load_default()
    mt = "KTX & ĐTĐH"
    mb = mdr.textbbox((0, 0), mt, font=f_mon)
    mdr.text(((MW - (mb[2] - mb[0])) // 2, 685), mt, font=f_mon, fill=(214, 34, 38))
    m_img.save(os.path.join(TEX_DIR, "ktx_monument_albedo.png"))

    # 11. MODERN WOOD-SLAT WC PAVILION FACADE (1024x512 Albedo + Warm Backlit Emission!)
    WW, WH = 1024, 512
    w_alb = Image.new("RGB", (WW, WH), (48, 50, 56))
    w_emi = Image.new("RGB", (WW, WH), (0, 0, 0))
    wa, we = ImageDraw.Draw(w_alb), ImageDraw.Draw(w_emi)
    # Warm vertical teak-wood louver slats along upper fascia & wings
    for sx in range(0, WW, 22):
        wa.rectangle([sx, 0, sx + 14, 145], fill=(186, 126, 72))
        we.rectangle([sx + 14, 18, sx + 20, 142], fill=(240, 168, 76))
    for sx in range(0, 260, 22):
        wa.rectangle([sx, 145, sx + 14, WH], fill=(168, 112, 62))
        wa.rectangle([WW - sx - 14, 145, WW - sx, WH], fill=(168, 112, 62))
    # Crisp glowing white "WC" signage & gender icons in center charcoal panel
    f_wc = ImageFont.truetype(fpath, 132) if fpath else ImageFont.load_default()
    wa.text((405, 225), "WC", font=f_wc, fill=(246, 248, 252))
    we.text((405, 225), "WC", font=f_wc, fill=(245, 248, 255))
    # Simple crisp male/female icon silhouettes on left of WC
    for ix, skirt_ic in ((315, False), (362, True)):
        wa.ellipse([ix - 14, 218, ix + 14, 246], fill=(245, 248, 252))
        we.ellipse([ix - 14, 218, ix + 14, 246], fill=(245, 248, 252))
        if skirt_ic:
            wa.polygon([(ix, 252), (ix + 22, 332), (ix - 22, 332)], fill=(245, 248, 252))
            we.polygon([(ix, 252), (ix + 22, 332), (ix - 22, 332)], fill=(245, 248, 252))
        else:
            wa.rectangle([ix - 14, 252, ix + 14, 332], fill=(245, 248, 252))
            we.rectangle([ix - 14, 252, ix + 14, 332], fill=(245, 248, 252))
    w_alb.save(os.path.join(TEX_DIR, "wc_wood_albedo.png"))
    w_emi.save(os.path.join(TEX_DIR, "wc_wood_emission.png"))

    # 12. MULTI-SPORT ACRYLIC COURT (2048x1024 — Blue-Teal + Coral Keys + Basketball/Volleyball Lines!)
    CW, CH = 2048, 1024
    c_img = Image.new("RGB", (CW, CH), (26, 118, 152))  # outer teal-blue acrylic surround
    cdr = ImageDraw.Draw(c_img)
    # Inner playing court (vibrant royal-cerulean blue)
    cdr.rectangle([120, 96, CW - 120, CH - 96], fill=(32, 106, 178), outline=(245, 247, 250), width=10)
    # Center line & coral-red center circle
    cdr.line([(CW // 2, 96), (CW // 2, CH - 96)], fill=(245, 247, 250), width=10)
    cdr.ellipse([CW // 2 - 145, CH // 2 - 145, CW // 2 + 145, CH // 2 + 145], fill=(208, 86, 62), outline=(245, 247, 250), width=10)
    # Left & Right coral-red basketball painted keys + 3-point arcs!
    cdr.rectangle([120, CH // 2 - 160, 470, CH // 2 + 160], fill=(208, 86, 62), outline=(245, 247, 250), width=9)
    cdr.rectangle([CW - 470, CH // 2 - 160, CW - 120, CH // 2 + 160], fill=(208, 86, 62), outline=(245, 247, 250), width=9)
    cdr.arc([120 - 260, CH // 2 - 330, 120 + 490, CH // 2 + 330], -75, 75, fill=(245, 247, 250), width=9)
    cdr.arc([CW - 120 - 490, CH // 2 - 330, CW - 120 + 260, CH // 2 + 330], 105, 255, fill=(245, 247, 250), width=9)
    cdr.ellipse([470 - 115, CH // 2 - 115, 470 + 115, CH // 2 + 115], outline=(245, 247, 250), width=8)
    cdr.ellipse([CW - 470 - 115, CH // 2 - 115, CW - 470 + 115, CH // 2 + 115], outline=(245, 247, 250), width=8)
    c_arr = np.asarray(c_img, dtype=np.float32) + rng.normal(0, 3.0, (CH, CW, 3))
    Image.fromarray(np.clip(c_arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "multicourt_albedo.png"))

    # 13. STRIPED FIFA ARTIFICIAL FOOTBALL TURF (2048x1024!)
    FW, FH = 2048, 1024
    f_img = Image.new("RGB", (FW, FH), (44, 128, 56))
    fdr = ImageDraw.Draw(f_img)
    # Alternating mowed emerald lawn stripes
    for st_i in range(16):
        x0 = st_i * (FW // 16)
        col = (46, 134, 58) if (st_i % 2 == 0) else (58, 148, 66)
        fdr.rectangle([x0, 0, x0 + FW // 16, FH], fill=col)
    # Crisp white FIFA pitch markings
    fdr.rectangle([90, 72, FW - 90, FH - 72], outline=(245, 248, 250), width=10)
    fdr.line([(FW // 2, 72), (FW // 2, FH - 72)], fill=(245, 248, 250), width=10)
    fdr.ellipse([FW // 2 - 150, FH // 2 - 150, FW // 2 + 150, FH // 2 + 150], outline=(245, 248, 250), width=10)
    fdr.ellipse([FW // 2 - 14, FH // 2 - 14, FW // 2 + 14, FH // 2 + 14], fill=(245, 248, 250))
    # Left & Right penalty boxes + goal boxes
    fdr.rectangle([90, FH // 2 - 240, 370, FH // 2 + 240], outline=(245, 248, 250), width=9)
    fdr.rectangle([90, FH // 2 - 125, 210, FH // 2 + 125], outline=(245, 248, 250), width=8)
    fdr.rectangle([FW - 370, FH // 2 - 240, FW - 90, FH // 2 + 240], outline=(245, 248, 250), width=9)
    fdr.rectangle([FW - 210, FH // 2 - 125, FW - 90, FH // 2 + 125], outline=(245, 248, 250), width=8)
    f_arr = np.asarray(f_img, dtype=np.float32) + rng.normal(0, 4.5, (FH, FW, 3))
    Image.fromarray(np.clip(f_arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "football_turf_albedo.png"))

    # 14. 4-LANE TERRACOTTA-RED TARTAN RUNNING TRACK (512x512)
    TW = 512
    t_img = Image.new("RGB", (TW, TW), (176, 68, 52))
    tdr = ImageDraw.Draw(t_img)
    for ln_i in range(5):
        lx = int(12 + ln_i * ((TW - 24) / 4.0))
        tdr.rectangle([lx - 4, 0, lx + 4, TW], fill=(242, 244, 246))
    t_arr = np.asarray(t_img, dtype=np.float32) + rng.normal(0, 5.5, (TW, TW, 3))
    Image.fromarray(np.clip(t_arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "tartan_track_albedo.png"))

    # 15. PLAIN KTX END-WALL WITH SINGLE VERTICAL STAIR-WINDOW SLIT (1024x1024 — matches final_step_95.png!)
    EW = 1024
    e_img = Image.new("RGB", (EW, EW), (238, 240, 244))
    edr = ImageDraw.Draw(e_img)
    # Subtle concrete floor slab seam lines across 12 floors
    for fl in range(12):
        fy = int(fl * (EW / 12.0))
        edr.line([(0, fy), (EW, fy)], fill=(214, 218, 224), width=3)
        # Narrow central recessed stair window slit (signature of BA/BC/BD/H-tower end walls!)
        edr.rectangle([EW // 2 - 34, fy + 16, EW // 2 + 34, fy + 66], fill=(56, 74, 94), outline=(196, 202, 210), width=3)
        edr.line([(EW // 2, fy + 16), (EW // 2, fy + 66)], fill=(210, 216, 224), width=3)
    e_arr = np.asarray(e_img, dtype=np.float32) + rng.normal(0, 2.5, (EW, EW, 3))
    Image.fromarray(np.clip(e_arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "dorm_endwall_albedo.png"))

    # 16. EXACT BD_D02 CYAN+YELLOW FACADE (1024x1024 — photo-match of final_step_95.png!)
    BW = 1024
    b_img = Image.new("RGB", (BW, BW), (48, 204, 222))  # vivid turquoise-cyan wall
    bdr = ImageDraw.Draw(b_img)
    # 2 vertical darker-teal window bay columns (at x=210..290 and x=734..814)
    bdr.rectangle([196, 0, 294, BW], fill=(22, 138, 162))
    bdr.rectangle([730, 0, 828, BW], fill=(22, 138, 162))
    # Iconic bright yellow vertical accent patch (mid-upper 5 floors, x=350..500!)
    bdr.rectangle([344, 145, 512, 620], fill=(244, 228, 72))
    # 10 residential floor rows of crisp recessed windows
    for fl in range(10):
        fy = int(fl * (BW / 10.0))
        bdr.line([(0, fy), (BW, fy)], fill=(38, 178, 198), width=3)
        for wx in (68, 216, 372, 444, 560, 646, 750, 888):
            bdr.rectangle([wx, fy + 24, wx + 56, fy + 74], fill=(42, 62, 84), outline=(228, 236, 242), width=3)
            bdr.line([(wx + 28, fy + 24), (wx + 28, fy + 74)], fill=(224, 232, 238), width=2)
    b_arr = np.asarray(b_img, dtype=np.float32) + rng.normal(0, 2.5, (BW, BW, 3))
    Image.fromarray(np.clip(b_arr, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "dorm_bd2_cyan_albedo.png"))

    # 17. HIGH-CONTRAST LOUVERED BALCONY FACADE (2048x2048 — matches BB3/BA3-5/BC/BD/BE in final_step_50.png!)
    LW2 = 2048
    lv_img = Image.new("RGB", (LW2, LW2), (226, 229, 234))
    lvdr = ImageDraw.Draw(lv_img)
    cn2, rn2 = 10, 12
    cw2, ch2 = LW2 // cn2, LW2 // rn2
    for r in range(rn2):
        y0 = r * ch2
        lvdr.rectangle([0, y0, LW2, y0 + 20], fill=(244, 246, 248))
        lvdr.rectangle([0, y0 + 20, LW2, y0 + 34], fill=(120, 126, 136))
        for c_i in range(cn2):
            x0 = c_i * cw2
            # Deep shadowed balcony recess with crisp concrete dividers & dense horizontal louver rails
            bx0, by0, bx1, by1 = x0 + 16, y0 + 28, x0 + cw2 - 16, y0 + ch2 - 4
            lvdr.rectangle([bx0, by0, bx1, by1], fill=(82, 90, 102))
            # Upper dark glass bay
            lvdr.rectangle([bx0 + 8, by0 + 6, bx1 - 8, by0 + 78], fill=(44, 58, 76))
            # Lower sunshade louver screen (distinctive horizontal concrete/metal slats!)
            for ly in range(by0 + 82, by1 - 4, 14):
                lvdr.rectangle([bx0 + 4, ly, bx1 - 4, ly + 6], fill=(198, 202, 208))
    lv_img.save(os.path.join(TEX_DIR, "dorm_louver_albedo.png"))

    print("Generated all ultra-sharp 2K #flycam-khub-cotco + Stage 130x76m + #flycam-khub-congchinh Dorm PBR textures!")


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
    build_broad_tree("tropical_tree.glb", blossom=False, seed=108)
    build_broad_tree("flame_tree.glb", blossom=True, seed=214)
    build_ornamental_shrub()
    generate_pbr_textures()
    print("ALL #flycam-khub-cotco HD 3D MODELS & 2K PBR TEXTURES BUILT SUCCESSFULLY!")
