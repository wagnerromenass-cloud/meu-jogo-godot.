"""Converte o `fir_tree_01` do Poly Haven (CC0, ~7,8 milhões de triângulos) em abetos de jogo.

Uso (pelo Python do venv do Blender, ver tools/art/setup_blender.sh):
  python tools/art/fir_trees.py <fir_tree_01_1k.gltf> <pasta_saida> [--preview <png>]

Saída em <pasta_saida>:
  fir_foliage_albedo.png / fir_foliage_normal.png   atlas de 8 ramos reais (4 de cima, 4 de lado)
  fir_wood_albedo.png / fir_wood_normal.png         madeira das 3 variantes cozida do original
  fir_impostor_albedo.png / fir_impostor_normal.png 8 vistas de cada variante (impostor)
  fir_a.glb, fir_b.glb, fir_c.glb                   objetos <id>_lod0 e <id>_lod1
  fir_meta.json                                     tamanhos, triângulos e dados do impostor

Técnica (docs/decisions/ADR-0004-realismo.md):
  - agulhas agrupadas por k-means (eixo vertical pesado: blocos achatados como os ramos);
  - cada bloco vira 2 cartões cruzados (de cima e de lado) com imagens de ramos reais renderizados
    no Cycles a partir da própria árvore (cor sem luz, normal em espaço tangente, transparência);
  - madeira reduzida e cozida (cor + normal) do original num atlas único;
  - cor de vértice: R = oclusão (profundidade na copa), G = peso do vento.
"""

import json
import math
import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import artlib  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

SEED = 20261214
VARIANTS = {
    # id: (objeto no glTF, blocos LOD0, blocos LOD1, triângulos de madeira LOD0, LOD1)
    "a": ("fir_tree_01_a_LOD0", 420, 130, 2400, 600),
    "b": ("fir_tree_01_b_LOD0", 330, 105, 2000, 500),
    "c": ("fir_tree_01_c_LOD0", 230, 80, 1800, 450),
}
Z_WEIGHT = 2.2  # peso do eixo vertical no agrupamento
SPRAY_SLOT = (1024, 512)  # tamanho de cada ramo no atlas de folhagem (2 colunas × 4 linhas)
IMPOSTOR_VIEWS = 8
IMPOSTOR_SLOT = (256, 512)
WOOD_TEX = 1024
# Triângulos por ilha de madeira mantida (galho decimado ≈ tubo de poucos lados).
ISLAND_TRIS = 16
# Cartão maior que o bloco: a máscara elíptica do ramo (artlib.edge_fade) come ~20% da área.
CARD_SCALE = 1.35
TIMINGS: dict = {}


def log(msg: str) -> None:
    print(f"[fir] {msg}", flush=True)


def tick(name: str, start: float) -> None:
    TIMINGS[name] = round(time.time() - start, 1)
    log(f"{name}: {TIMINGS[name]} s")


# --- preparação ------------------------------------------------------------------------------------
def prepare(gltf: str) -> dict:
    t = time.time()
    artlib.reset_scene()
    objs = {o.name: o for o in artlib.import_gltf(gltf)}
    trees = {}
    for vid, (name, *_rest) in VARIANTS.items():
        obj = objs[name]
        obj.location = (0.0, 0.0, 0.0)
        co, _tris, _c, _a = artlib.mesh_arrays(obj)
        low = co[co[:, 2] < co[:, 2].min() + 0.6]
        base = Vector((float(low[:, 0].mean()), float(low[:, 1].mean()), float(co[:, 2].min())))
        obj.data.transform(Matrix.Translation(-base))
        parts = artlib.separate_by_material(obj)
        twig = [p for p in parts if "twig" in p.active_material.name]
        wood = [p for p in parts if "twig" not in p.active_material.name]
        twig_obj = twig[0]
        twig_obj.name = f"twig_{vid}"
        wood_obj = artlib.join(wood, f"wood_hi_{vid}")
        trees[vid] = {"twig": twig_obj, "wood": wood_obj}
        log(f"{vid}: agulhas {artlib.tri_count(twig_obj)} tri, madeira {artlib.tri_count(wood_obj)} tri")
    tick("importar_e_separar", t)
    return trees


def add_cluster_mask(mat) -> None:
    """No material das agulhas: mostra só o bloco `cluster_sel` (ou tudo se `show_all` = 1)."""
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
    src = out.inputs["Surface"].links[0].from_socket
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_type = "GEOMETRY"
    attr.attribute_name = "cluster"
    sel = nt.nodes.new("ShaderNodeValue")
    sel.name = "cluster_sel"
    sel.outputs[0].default_value = -1.0
    cmp = nt.nodes.new("ShaderNodeMath")
    cmp.operation = "COMPARE"
    cmp.inputs[2].default_value = 0.5
    nt.links.new(attr.outputs["Fac"], cmp.inputs[0])
    nt.links.new(sel.outputs[0], cmp.inputs[1])
    show_all = nt.nodes.new("ShaderNodeValue")
    show_all.name = "show_all"
    show_all.outputs[0].default_value = 0.0
    mx = nt.nodes.new("ShaderNodeMath")
    mx.operation = "MAXIMUM"
    nt.links.new(cmp.outputs[0], mx.inputs[0])
    nt.links.new(show_all.outputs[0], mx.inputs[1])
    transparent = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mx.outputs[0], mix.inputs[0])
    nt.links.new(transparent.outputs[0], mix.inputs[1])
    nt.links.new(src, mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])


def set_mask(mat, cluster: int, show_all: bool) -> None:
    nodes = mat.node_tree.nodes
    nodes["cluster_sel"].outputs[0].default_value = float(cluster)
    nodes["show_all"].outputs[0].default_value = 1.0 if show_all else 0.0


# --- agrupamento e geometria dos cartões ---------------------------------------------------------
def cluster_foliage(twig_obj, k: int, seed: int) -> dict:
    _co, _tris, centers, areas = artlib.mesh_arrays(twig_obj)
    scaled = centers * np.array([1.0, 1.0, Z_WEIGHT], np.float32)
    cent, labels = artlib.kmeans(scaled, k, seed, weights=areas)
    return {"centers": centers, "areas": areas, "labels": labels, "k": k}


def crown_profile(points, bins: int = 24):
    """Raio máximo da copa por faixa de altura (para oclusão e normais)."""
    z = points[:, 2]
    r = np.linalg.norm(points[:, :2], axis=1)
    zmin, zmax = float(z.min()), float(z.max())
    edges = np.linspace(zmin, zmax, bins + 1)
    radius = np.zeros(bins, np.float32)
    for i in range(bins):
        sel = (z >= edges[i]) & (z <= edges[i + 1])
        radius[i] = np.percentile(r[sel], 95) if sel.sum() > 20 else 0.0
    radius = np.maximum(radius, 0.3)
    return {"zmin": zmin, "zmax": zmax, "edges": edges, "radius": radius}


def crown_radius_at(profile, z) -> np.ndarray:
    mids = 0.5 * (profile["edges"][1:] + profile["edges"][:-1])
    return np.interp(z, mids, profile["radius"])


def cluster_frames(cl: dict) -> list:
    """Para cada bloco: eixos, centro e extensões dos cartões de cima e de lado."""
    frames = []
    pts_all, labels = cl["centers"], cl["labels"]
    up = np.array([0.0, 0.0, 1.0])
    for j in range(cl["k"]):
        pts = pts_all[labels == j]
        if len(pts) < 30:
            continue
        axes, m = artlib.pca_axes(pts)
        a1 = axes[0]
        radial = np.array([m[0], m[1], 0.0])
        if np.dot(a1, radial) < 0:
            a1 = -a1
        n_top = axes[2] if axes[2][2] >= 0 else -axes[2]
        a2 = np.cross(n_top, a1)
        a2 /= np.linalg.norm(a2)
        b = up - a1 * np.dot(up, a1)
        if np.linalg.norm(b) < 1e-3:
            b = a2.copy()
        b /= np.linalg.norm(b)
        rel = pts - m
        u = rel @ a1
        v = rel @ a2
        w = rel @ b
        u0, u1 = np.percentile(u, [2, 98])
        v0, v1 = np.percentile(v, [3, 97])
        w0, w1 = np.percentile(w, [3, 97])
        length = u1 - u0
        if w1 - w0 < 0.35 * length:
            mid = 0.5 * (w0 + w1)
            w0, w1 = mid - 0.175 * length, mid + 0.175 * length
        frames.append(
            {
                "id": j,
                "m": m,
                "a1": a1,
                "a2": a2,
                "b": b,
                "u": (u0, u1),
                "v": (v0, v1),
                "w": (w0, w1),
                "count": int(len(pts)),
            }
        )
    return frames


def extract_faces(obj, cluster_ids: list, name: str):
    """Copia para um objeto novo só as faces dos blocos dados (render rápido, sem máscara)."""
    me = obj.data
    labels = np.empty(len(me.polygons), np.int32)
    me.attributes["cluster"].data.foreach_get("value", labels)
    face_sel = np.isin(labels, cluster_ids)
    loops = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loops)
    vert_sel = np.zeros(len(me.vertices), bool)
    vert_sel[loops.reshape(-1, 3)[face_sel].ravel()] = True
    artlib.select_only([obj])
    me.vertices.foreach_set("select", vert_sel)
    me.edges.foreach_set("select", np.zeros(len(me.edges), bool))
    me.polygons.foreach_set("select", face_sel)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.duplicate()
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    new = next(o for o in bpy.context.selected_objects if o != obj)
    new.name = name
    log(f"{name}: {artlib.tri_count(new)} tri copiados")
    return new


# --- atlas de ramos -------------------------------------------------------------------------------
def pick_sprays(frames: list, n: int = 4) -> list:
    good = []
    for f in frames:
        length = f["u"][1] - f["u"][0]
        width = f["v"][1] - f["v"][0]
        if 0.9 <= length <= 2.6 and 0.3 <= width / length <= 0.65:
            good.append(f)
    good.sort(key=lambda f: -f["count"])
    picked = []
    for f in good:
        if all(np.linalg.norm(f["m"] - p["m"]) > 1.5 for p in picked):
            picked.append(f)
        if len(picked) == n:
            break
    if len(picked) < n:
        raise RuntimeError(f"só {len(picked)} ramos adequados para o atlas")
    return picked


def render_spray_atlas(tree: dict, frames: list, out_dir: str, tmp: str) -> None:
    t = time.time()
    twig = tree["twig"]
    twig_mat = twig.active_material
    sprays = pick_sprays(frames)
    spray_obj = extract_faces(twig, [f["id"] for f in sprays], "sprays")
    twig.hide_render = True
    tree["wood"].hide_render = True
    artlib.setup_cycles(64, *SPRAY_SLOT)
    cam = artlib.ortho_camera()
    sw, sh = SPRAY_SLOT
    albedo = np.zeros((sh * 4, sw * 2, 3), np.float32)
    normal = np.zeros((sh * 4, sw * 2, 3), np.float32)
    alpha = np.zeros((sh * 4, sw * 2), np.float32)
    for i, f in enumerate(sprays):
        set_mask(twig_mat, f["id"], False)
        length = (f["u"][1] - f["u"][0]) * 1.06
        cu = 0.5 * (f["u"][0] + f["u"][1])
        for col, (axis, rng) in enumerate(((f["a2"], f["v"]), (f["b"], f["w"]))):
            cv = 0.5 * (rng[0] + rng[1])
            center = f["m"] + f["a1"] * cu + axis * cv
            artlib.place_camera(cam, center, f["a1"], axis, length)
            res = artlib.render_passes(os.path.join(tmp, f"spray_{i}_{col}.exr"))
            a = res["alpha"]
            rgb = artlib.unpremultiply(res["albedo"], a)
            ao = artlib.unpremultiply(res["ao"], a)
            rgb = rgb * (0.55 + 0.45 * np.clip(ao, 0, 1))[..., None]
            nrm = artlib.to_tangent_normal(res["normal"], a, f["a1"], axis)
            y0, x0 = i * sh, col * sw
            albedo[y0 : y0 + sh, x0 : x0 + sw] = rgb
            normal[y0 : y0 + sh, x0 : x0 + sw] = nrm
            alpha[y0 : y0 + sh, x0 : x0 + sw] = artlib.edge_fade(a, seed=i * 2 + col)
    tree["wood"].hide_render = False
    twig.hide_render = False
    bpy.data.objects.remove(spray_obj, do_unlink=True)
    srgb = artlib.linear_to_srgb(artlib.bleed(albedo, alpha))
    artlib.save_png(os.path.join(out_dir, "fir_foliage_albedo.png"), srgb, alpha)
    artlib.save_png(os.path.join(out_dir, "fir_foliage_normal.png"), artlib.bleed(normal, alpha, 8))
    tick("atlas_de_ramos", t)


# --- cartões ----------------------------------------------------------------------------------------
def build_cards(vid: str, frames: list, profile: dict, lod: int, height: float):
    """Malha de cartões: por bloco, um de cima e um de lado, 2 segmentos ao longo do ramo."""
    rng = np.random.default_rng(SEED + lod * 101 + ord(vid))
    sw_uv, sh_uv = 0.5, 0.25  # tamanho de um ramo no atlas (UV)
    co, tris, uvs, cols, nrms = [], [], [], [], []
    rmax_all = float(profile["radius"].max())
    for f in frames:
        slot = int(rng.integers(4))
        for col, (axis, rng_ax) in enumerate(((f["a2"], f["v"]), (f["b"], f["w"]))):
            base = len(co)
            # mesmo enquadramento do render do ramo (2:1), para não esticar a imagem
            length = (f["u"][1] - f["u"][0]) * CARD_SCALE
            cu = 0.5 * (f["u"][0] + f["u"][1])
            cv = 0.5 * (rng_ax[0] + rng_ax[1])
            plane_n = np.cross(f["a1"], axis)
            for su in (0.0, 0.5, 1.0):
                for sv in (0.0, 1.0):
                    p = f["m"] + f["a1"] * (cu + (su - 0.5) * length) + axis * (cv + (sv - 0.5) * length * 0.5)
                    co.append(p)
                    uu = col * sw_uv + su * sw_uv
                    vv = slot * sh_uv + (1.0 - sv) * sh_uv
                    uvs.append((uu, 1.0 - vv))  # Blender: V para cima
                    r = math.hypot(p[0], p[1])
                    rc = float(crown_radius_at(profile, p[2]))
                    depth = min(r / max(rc, 0.3), 1.0)
                    top = (p[2] - profile["zmin"]) / max(profile["zmax"] - profile["zmin"], 1.0)
                    ao = (0.42 + 0.58 * depth**0.8) * (0.82 + 0.18 * top)
                    wind = min(0.25 + 0.75 * r / max(rmax_all, 0.5), 1.0) * (0.6 + 0.4 * su)
                    cols.append((ao, wind, 0.0, 1.0))
                    radial = np.array([p[0], p[1], (p[2] - height * 0.55) * 0.35])
                    radial /= max(np.linalg.norm(radial), 1e-4)
                    pn = plane_n if np.dot(plane_n, radial) >= 0 else -plane_n
                    n = pn * 0.45 + radial * 0.55
                    nrms.append(n / np.linalg.norm(n))
            for iu in range(2):
                a = base + iu * 2
                tris.append((a, a + 2, a + 1))
                tris.append((a + 1, a + 2, a + 3))
    co = np.array(co, np.float32)
    tris = np.array(tris, np.int32)
    loops = tris.ravel()
    obj = artlib.build_mesh(
        f"fir_{vid}_cards_{lod}",
        co,
        tris,
        uvs=np.array(uvs, np.float32)[loops],
        colors=np.array(cols, np.float32)[loops],
    )
    me = obj.data
    me.shade_smooth()
    me.normals_split_custom_set([tuple(x) for x in np.array(nrms, np.float32)[loops]])
    return obj


# --- madeira ----------------------------------------------------------------------------------------
def make_material(name: str, image=None):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    if image is not None:
        nt = mat.node_tree
        node = nt.nodes.get("bake_target") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "bake_target"
        node.image = image
        nt.nodes.active = node
    return mat


def bake_wood(vid: str, wood_hi, target_tris: int, image_albedo, image_normal):
    lo = wood_hi.copy()
    lo.data = wood_hi.data.copy()
    lo.name = f"fir_{vid}_wood_lod0"
    bpy.context.scene.collection.objects.link(lo)
    islands = artlib.prune_islands(lo, target_tris // ISLAND_TRIS)
    log(f"{vid}: madeira com {islands} ilhas, mantidas {target_tris // ISLAND_TRIS}")
    artlib.decimate(lo, target_tris)
    me = lo.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    artlib.select_only([lo])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    me.materials.clear()
    bake = bpy.context.scene.render.bake
    bake.use_selected_to_active = True
    bake.cage_extrusion = 0.06
    bake.max_ray_distance = 0.25
    bake.margin = 6
    bake.use_clear = True
    sc = bpy.context.scene
    sc.cycles.samples = 4
    for kind, image in (("DIFFUSE", image_albedo), ("NORMAL", image_normal)):
        me.materials.clear()
        me.materials.append(make_material(f"bake_{kind}_{vid}", image))
        artlib.select_only([wood_hi, lo], lo)
        if kind == "DIFFUSE":
            bake.use_pass_direct = False
            bake.use_pass_indirect = False
            bake.use_pass_color = True
            bpy.ops.object.bake(type="DIFFUSE")
        else:
            bake.normal_space = "TANGENT"
            bpy.ops.object.bake(type="NORMAL")
    return lo


def wood_colors(obj, height: float) -> None:
    pos = artlib.corner_positions(obj)
    h = np.clip(pos[:, 2] / max(height, 1.0), 0.0, 1.0)
    r = np.linalg.norm(pos[:, :2], axis=1)
    ao = 0.75 + 0.25 * h
    wind = np.clip(0.25 * h**2 + 0.4 * np.clip(r / 3.0, 0, 1), 0.0, 1.0)
    cols = np.stack([ao, wind, np.zeros_like(ao), np.ones_like(ao)], axis=1)
    artlib.set_corner_colors(obj, cols)


# --- impostor ----------------------------------------------------------------------------------------
def render_impostor(vid: str, tree: dict, row: int, atlas: dict, tmp: str, height: float) -> dict:
    artlib.setup_cycles(48, *IMPOSTOR_SLOT)
    set_mask(tree["twig"].active_material, -1, True)
    cam = artlib.ortho_camera()
    frame_h = height * 1.04
    sw, sh = IMPOSTOR_SLOT
    for i in range(IMPOSTOR_VIEWS):
        yaw = 2.0 * math.pi * i / IMPOSTOR_VIEWS
        # vista i: câmera no lado +X girado por yaw, olhando para o tronco
        back = np.array([math.sin(yaw), -math.cos(yaw), 0.0])
        right = np.cross(np.array([0.0, 0.0, 1.0]), back)
        center = np.array([0.0, 0.0, frame_h * 0.5 - height * 0.02])
        # ortho_scale vale para o maior lado da imagem (a altura, quadro 1:2)
        artlib.place_camera(cam, center, right, (0.0, 0.0, 1.0), frame_h)
        res = artlib.render_passes(os.path.join(tmp, f"imp_{vid}_{i}.exr"))
        a = res["alpha"]
        rgb = artlib.unpremultiply(res["albedo"], a)
        ao = np.clip(artlib.unpremultiply(res["ao"], a), 0, 1)
        rgb = rgb * (0.45 + 0.55 * ao)[..., None]
        nrm = artlib.to_tangent_normal(res["normal"], a, right, (0.0, 0.0, 1.0))
        y0, x0 = row * sh, i * sw
        atlas["albedo"][y0 : y0 + sh, x0 : x0 + sw] = rgb
        atlas["normal"][y0 : y0 + sh, x0 : x0 + sw] = nrm
        atlas["alpha"][y0 : y0 + sh, x0 : x0 + sw] = a
    set_mask(tree["twig"].active_material, -1, False)
    return {"row": row, "frame_height": frame_h, "frame_width": frame_h * 0.5}


# --- exportação ---------------------------------------------------------------------------------------
def export_glb(path: str, objs: list) -> None:
    artlib.select_only(objs)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_image_format="NONE",
        export_vertex_color="ACTIVE",
        # Só a camada ativa: o padrão (todas) cria um COLOR_0 branco e o Godot lê o COLOR_0.
        export_all_vertex_colors=False,
        export_normals=True,
        export_tangents=False,
        export_yup=True,
        export_apply=True,
        export_animations=False,
    )


def finalize_lod(vid: str, lod: int, wood, cards):
    wood.data.materials.clear()
    wood.data.materials.append(make_material("fir_wood"))
    cards.data.materials.clear()
    cards.data.materials.append(make_material("fir_foliage"))
    obj = artlib.join([wood, cards], f"fir_{vid}_lod{lod}")
    return obj


def main() -> int:
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    gltf, out_dir = args[0], args[1]
    os.makedirs(out_dir, exist_ok=True)
    tmp = os.path.join(os.path.expanduser("~/.cache/floresta-assets/tmp/fir"))
    os.makedirs(tmp, exist_ok=True)
    trees = prepare(gltf)
    meta = {"variants": {}, "source": "Poly Haven fir_tree_01 (CC0)", "timings": TIMINGS}

    t = time.time()
    clusters = {}
    for vid, (_name, k0, k1, _w0, _w1) in VARIANTS.items():
        twig = trees[vid]["twig"]
        cl0 = cluster_foliage(twig, k0, SEED)
        cl1 = cluster_foliage(twig, k1, SEED + 7)
        attr = twig.data.attributes.new("cluster", "INT", "FACE")
        attr.data.foreach_set("value", cl0["labels"])
        add_cluster_mask(twig.active_material) if vid == "a" else None
        clusters[vid] = (cl0, cl1)
    # todas as variantes usam o mesmo material de agulhas após a máscara
    shared_twig = trees["a"]["twig"].active_material
    for vid in VARIANTS:
        trees[vid]["twig"].data.materials[0] = shared_twig
    tick("agrupamento", t)

    frames_a = cluster_frames(clusters["a"][0])
    for other in ("b", "c"):
        trees[other]["twig"].hide_render = True
        trees[other]["wood"].hide_render = True
    render_spray_atlas(trees["a"], frames_a, out_dir, tmp)

    t = time.time()
    size = (IMPOSTOR_SLOT[1] * 4, IMPOSTOR_SLOT[0] * IMPOSTOR_VIEWS)
    atlas = {
        "albedo": np.zeros((*size, 3), np.float32),
        "normal": np.zeros((*size, 3), np.float32),
        "alpha": np.zeros(size, np.float32),
    }
    for row, vid in enumerate(VARIANTS):
        for other in VARIANTS:
            hide = other != vid
            trees[other]["twig"].hide_render = hide
            trees[other]["wood"].hide_render = hide
        height = float(trees[vid]["twig"].dimensions.z)
        height = max(height, float(trees[vid]["wood"].dimensions.z))
        imp = render_impostor(vid, trees[vid], row, atlas, tmp, height)
        meta["variants"][vid] = {"height": round(height, 3), "impostor": imp}
    for vid in VARIANTS:
        trees[vid]["twig"].hide_render = False
        trees[vid]["wood"].hide_render = False
    srgb = artlib.linear_to_srgb(artlib.bleed(atlas["albedo"], atlas["alpha"]))
    artlib.save_png(os.path.join(out_dir, "fir_impostor_albedo.png"), srgb, atlas["alpha"])
    artlib.save_png(
        os.path.join(out_dir, "fir_impostor_normal.png"), artlib.bleed(atlas["normal"], atlas["alpha"], 8)
    )
    tick("impostores", t)

    t = time.time()
    wood_albedo, wood_normal = {}, {}
    lods = {}
    for vid, (_name, _k0, _k1, w0, w1) in VARIANTS.items():
        img_a = bpy.data.images.new(f"wood_albedo_{vid}", WOOD_TEX, WOOD_TEX, alpha=False)
        img_n = bpy.data.images.new(f"wood_normal_{vid}", WOOD_TEX, WOOD_TEX, alpha=False)
        img_n.colorspace_settings.name = "Non-Color"
        lo0 = bake_wood(vid, trees[vid]["wood"], w0, img_a, img_n)
        lo1 = lo0.copy()
        lo1.data = lo0.data.copy()
        lo1.name = f"fir_{vid}_wood_lod1"
        bpy.context.scene.collection.objects.link(lo1)
        artlib.prune_islands(lo1, w1 // ISLAND_TRIS)
        artlib.decimate(lo1, w1)
        wood_albedo[vid] = np.array(img_a.pixels[:], np.float32).reshape(WOOD_TEX, WOOD_TEX, 4)
        wood_normal[vid] = np.array(img_n.pixels[:], np.float32).reshape(WOOD_TEX, WOOD_TEX, 4)
        lods[vid] = [lo0, lo1]
    tick("madeira", t)

    # atlas de madeira 2048×2048: a, b, c nos quadrantes (o quarto fica para o pinheiro)
    quads = {"a": (0, 0), "b": (1, 0), "c": (0, 1)}
    full = WOOD_TEX * 2
    alb = np.zeros((full, full, 3), np.float32)
    nor = np.tile(np.array([0.5, 0.5, 1.0], np.float32), (full, full, 1))
    for vid, (qx, qy) in quads.items():
        # pixels do Blender: linha 0 = base da imagem
        a_img = np.flipud(wood_albedo[vid][..., :3])
        n_img = np.flipud(wood_normal[vid][..., :3])
        y0, x0 = qy * WOOD_TEX, qx * WOOD_TEX
        alb[y0 : y0 + WOOD_TEX, x0 : x0 + WOOD_TEX] = a_img
        nor[y0 : y0 + WOOD_TEX, x0 : x0 + WOOD_TEX] = n_img
        for lo in lods[vid]:
            layer = lo.data.uv_layers[0]
            uv = np.empty(len(layer.data) * 2, np.float32)
            layer.data.foreach_get("uv", uv)
            uv = uv.reshape(-1, 2) * 0.5
            uv[:, 0] += qx * 0.5
            uv[:, 1] += (1 - qy) * 0.5  # V do Blender cresce para cima
            layer.data.foreach_set("uv", uv.ravel())
    artlib.save_png(os.path.join(out_dir, "fir_wood_albedo.png"), artlib.linear_to_srgb(alb))
    artlib.save_png(os.path.join(out_dir, "fir_wood_normal.png"), nor)

    t = time.time()
    for vid, (_name, k0, k1, _w0, _w1) in VARIANTS.items():
        twig = trees[vid]["twig"]
        co, _t, centers, _a = artlib.mesh_arrays(twig)
        profile = crown_profile(centers)
        height = meta["variants"][vid]["height"]
        objs = []
        tris = {}
        for lod, cl in enumerate(clusters[vid]):
            frames = cluster_frames(cl)
            cards = build_cards(vid, frames, profile, lod, height)
            wood = lods[vid][lod]
            wood_colors(wood, height)
            obj = finalize_lod(vid, lod, wood, cards)
            tris[f"lod{lod}"] = artlib.tri_count(obj)
            objs.append(obj)
        export_glb(os.path.join(out_dir, f"fir_{vid}.glb"), objs)
        meta["variants"][vid]["triangles"] = tris
        meta["variants"][vid]["crown_radius"] = round(float(profile["radius"].max()), 3)
    tick("cartoes_e_exportacao", t)

    with open(os.path.join(out_dir, "fir_meta.json"), "w") as fh:
        json.dump(meta, fh, indent=2)
    log(json.dumps(meta["variants"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
