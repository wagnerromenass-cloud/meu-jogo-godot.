"""Funções comuns do pipeline de arte (rodam no Blender como módulo Python: `bpy`).

Convenções (docs/ART_STANDARDS.md): metros, Z para cima no Blender (o exportador glTF converte
para +Y do Godot), normal maps em convenção OpenGL, cor de vértice R = oclusão, G = peso do vento.
"""

import math
import os

import bpy
import numpy as np
import OpenEXR
from mathutils import Matrix, Vector
from PIL import Image


# --- cena -------------------------------------------------------------------------------------
def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_gltf(path: str) -> list:
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o.type == "MESH"]


def select_only(objs: list, active=None) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or (objs[0] if objs else None)


def separate_by_material(obj) -> list:
    """Separa `obj` em um objeto por material. Retorna os objetos resultantes."""
    select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    return list(bpy.context.selected_objects)


def join(objs: list, name: str):
    select_only(objs, objs[0])
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    return obj


def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def decimate(obj, target_tris: int, passes: int = 5) -> None:
    """Reduz por colapso de arestas; repete enquanto progride (fotogrametria às vezes trava
    no primeiro passe por costuras de UV)."""
    for _ in range(passes):
        current = tri_count(obj)
        if current <= target_tris * 1.02:
            return
        mod = obj.modifiers.new("decimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = target_tris / current
        mod.use_collapse_triangulate = True
        select_only([obj])
        bpy.ops.object.modifier_apply(modifier=mod.name)
        if tri_count(obj) >= current * 0.97:
            # Sem progresso: solda vértices duplicados e tenta de novo.
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.remove_doubles(threshold=0.0005)
            bpy.ops.object.mode_set(mode="OBJECT")


def mesh_islands(obj) -> tuple:
    """Ilhas conectadas (vértices soldados por posição): (rótulo por triângulo, nº de ilhas)."""
    co, tris, _c, _a = mesh_arrays(obj)
    _u, weld = np.unique(np.round(co / 1e-4).astype(np.int64), axis=0, return_inverse=True)
    weld = weld.ravel()
    parent = np.arange(weld.max() + 1)

    def find(x: int) -> int:
        root = x
        while parent[root] != root:
            root = parent[root]
        while parent[x] != root:
            parent[x], x = root, parent[x]
        return root

    for a, b, c in weld[tris]:
        ra, rb, rc = find(a), find(b), find(c)
        parent[rb] = ra
        parent[find(rc)] = ra
    roots = np.array([find(v) for v in weld[tris[:, 0]]])
    _r, labels = np.unique(roots, return_inverse=True)
    return labels.ravel(), int(labels.max()) + 1


def prune_islands(obj, keep: int) -> int:
    """Apaga as ilhas pequenas (galhinhos soltos), mantendo as `keep` de maior extensão.

    Decimar não reduz uma ilha abaixo de alguns triângulos; árvores com milhares de galhos
    soltos só cabem no orçamento sem os menores (que a folhagem esconde).
    """
    labels, count = mesh_islands(obj)
    if count <= keep:
        return count
    co, tris, _c, _a = mesh_arrays(obj)
    pts = co[tris].reshape(-1, 3)
    lab3 = np.repeat(labels, 3)
    lo = np.full((count, 3), np.inf, np.float32)
    hi = np.full((count, 3), -np.inf, np.float32)
    np.minimum.at(lo, lab3, pts)
    np.maximum.at(hi, lab3, pts)
    extent = np.linalg.norm(hi - lo, axis=1)
    kept = set(np.argsort(-extent)[:keep].tolist())
    remove = np.array([label not in kept for label in labels])
    select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.data.polygons.foreach_set("select", remove)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="FACE")
    bpy.ops.object.mode_set(mode="OBJECT")
    return count


# --- dados da malha em numpy --------------------------------------------------------------------
def mesh_arrays(obj) -> tuple:
    """(vértices Nx3, triângulos Mx3, centros Mx3, áreas M) em coordenadas locais. Só triângulos."""
    me = obj.data
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    totals = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_total", totals)
    if not (totals == 3).all():
        raise ValueError(f"{obj.name}: a malha precisa ser só de triângulos")
    loops = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loops)
    tris = loops.reshape(-1, 3)
    centers = co[tris].mean(axis=1)
    a, b, c = co[tris[:, 0]], co[tris[:, 1]], co[tris[:, 2]]
    areas = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    return co, tris, centers, areas


def build_mesh(name: str, co, tris, uvs=None, colors=None, mat_index=None):
    """Cria um objeto a partir de arrays. `uvs` e `colors` por canto (len = 3*M)."""
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(co))
    me.vertices.foreach_set("co", np.asarray(co, np.float32).ravel())
    n = len(tris)
    me.loops.add(n * 3)
    me.loops.foreach_set("vertex_index", np.asarray(tris, np.int32).ravel())
    me.polygons.add(n)
    me.polygons.foreach_set("loop_start", np.arange(0, n * 3, 3, dtype=np.int32))
    if mat_index is not None:
        me.polygons.foreach_set("material_index", np.asarray(mat_index, np.int32))
    if uvs is not None:
        layer = me.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.asarray(uvs, np.float32).ravel())
    if colors is not None:
        attr = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        attr.data.foreach_set("color", np.asarray(colors, np.float32).ravel())
        me.color_attributes.active_color = attr
        me.color_attributes.render_color_index = 0
    me.update()
    me.validate()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def set_corner_colors(obj, colors) -> None:
    """Substitui as cores de vértice (por canto) do objeto por `colors` (Lx4)."""
    me = obj.data
    for attr in list(me.color_attributes):
        me.color_attributes.remove(attr)
    attr = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    attr.data.foreach_set("color", np.asarray(colors, np.float32).ravel())
    me.color_attributes.active_color = attr


def corner_positions(obj):
    me = obj.data
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    loops = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loops)
    return co.reshape(-1, 3)[loops]


# --- agrupamento ---------------------------------------------------------------------------------
def kmeans(points, k: int, seed: int, weights=None, iters: int = 20, sample: int = 60000):
    """k-means simples (k-means++ numa amostra). Retorna (centros kx3, rótulos N)."""
    rng = np.random.default_rng(seed)
    n = len(points)
    idx = rng.choice(n, size=min(sample, n), replace=False, p=None)
    pts = points[idx]
    w = None if weights is None else weights[idx]
    centers = [pts[rng.integers(len(pts))]]
    d2 = np.sum((pts - centers[0]) ** 2, axis=1)
    for _ in range(1, k):
        prob = d2 if w is None else d2 * w
        prob = prob / prob.sum()
        centers.append(pts[rng.choice(len(pts), p=prob)])
        d2 = np.minimum(d2, np.sum((pts - centers[-1]) ** 2, axis=1))
    centers = np.array(centers)
    for _ in range(iters):
        labels = _assign(pts, centers)
        for j in range(k):
            sel = labels == j
            if sel.any():
                ww = None if w is None else w[sel]
                centers[j] = np.average(pts[sel], axis=0, weights=ww)
    return centers, _assign(points, centers)


def _assign(points, centers, chunk: int = 200000):
    labels = np.empty(len(points), np.int32)
    cn = np.sum(centers**2, axis=1)
    for s in range(0, len(points), chunk):
        p = points[s : s + chunk]
        d = cn[None, :] - 2.0 * p @ centers.T
        labels[s : s + chunk] = np.argmin(d, axis=1)
    return labels


def pca_axes(points):
    """Eixos principais (linhas: maior → menor variância) e centróide."""
    m = points.mean(axis=0)
    cov = np.cov((points - m).T)
    vals, vecs = np.linalg.eigh(cov)
    order = np.argsort(vals)[::-1]
    return vecs[:, order].T, m


# --- render e imagens -----------------------------------------------------------------------------
def setup_cycles(samples: int, width: int, height: int, transparent: bool = True) -> None:
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 2
    sc.cycles.diffuse_bounces = 1
    sc.cycles.glossy_bounces = 0
    sc.cycles.transmission_bounces = 0
    sc.cycles.transparent_max_bounces = 256
    sc.render.resolution_x = width
    sc.render.resolution_y = height
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = transparent
    if sc.world is None:
        sc.world = bpy.data.worlds.new("world")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (1.0, 1.0, 1.0, 1.0)
    bg.inputs[1].default_value = 1.0
    sc.world.light_settings.distance = 1.0
    vl = sc.view_layers[0]
    vl.use_pass_diffuse_color = True
    vl.use_pass_normal = True
    vl.use_pass_ambient_occlusion = True
    fmt = sc.render.image_settings
    if hasattr(fmt, "media_type"):
        fmt.media_type = "MULTI_LAYER_IMAGE"
    fmt.file_format = "OPEN_EXR_MULTILAYER"
    fmt.color_depth = "32"


def ortho_camera(name: str = "bake_cam"):
    cam = bpy.data.objects.get(name)
    if cam is None:
        data = bpy.data.cameras.new(name)
        data.type = "ORTHO"
        cam = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    return cam


def place_camera(cam, center, right, up, width: float, distance: float = 50.0) -> None:
    """Câmera ortográfica olhando para `center`; eixo X da imagem = `right`, Y = `up`."""
    right = Vector(right).normalized()
    up = Vector(up).normalized()
    back = right.cross(up).normalized()
    up = back.cross(right).normalized()
    rot = Matrix((right, up, back)).transposed()
    cam.matrix_world = Matrix.Translation(Vector(center) + back * distance) @ rot.to_4x4()
    cam.data.ortho_scale = width
    cam.data.clip_start = 0.01
    cam.data.clip_end = distance * 2.0


def render_passes(path: str) -> dict:
    """Renderiza para EXR multicamada e devolve {'alpha','albedo','normal','ao'} (H×W, linha 0 = topo)."""
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    channels = {}
    # O Blender 5 grava um EXR de várias partes (uma por pass).
    for part in OpenEXR.File(path, separate_channels=True).parts:
        channels.update(part.channels)

    def get(*names):
        for n in names:
            for key in channels:
                if key.endswith(n):
                    return np.asarray(channels[key].pixels, np.float32)
        raise KeyError(f"{names} não encontrado em {sorted(channels)}")

    def stack(prefix, comps):
        out = []
        for c in comps:
            out.append(get(f"{prefix}.{c}"))
        return np.stack(out, axis=-1)

    return {
        "alpha": get("Combined.A"),
        "albedo": stack("Diffuse Color", "RGB"),
        "normal": stack("Normal", "XYZ"),
        "ao": get("Ambient Occlusion.R"),
    }


def unpremultiply(img, alpha):
    a = np.maximum(alpha, 1e-4)[..., None] if img.ndim == 3 else np.maximum(alpha, 1e-4)
    return np.where((alpha > 1e-4)[..., None] if img.ndim == 3 else alpha > 1e-4, img / a, 0.0)


def to_tangent_normal(world_normal, alpha, right, up) -> np.ndarray:
    """Normal de mundo → espaço tangente da imagem (convenção OpenGL), codificada em 0–1."""
    right = np.array(right, np.float32)
    up = np.array(up, np.float32)
    right /= np.linalg.norm(right)
    up = up - right * np.dot(up, right)
    up /= np.linalg.norm(up)
    back = np.cross(right, up)
    n = unpremultiply(world_normal, alpha)
    t = np.stack([n @ right, n @ up, n @ back], axis=-1)
    t[..., 2] = np.abs(t[..., 2])  # folhas de dupla face: sempre voltadas para a câmera
    length = np.linalg.norm(t, axis=-1, keepdims=True)
    t = np.where(length > 1e-4, t / np.maximum(length, 1e-4), np.array([0.0, 0.0, 1.0]))
    return t * 0.5 + 0.5


def linear_to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1.0 / 2.4) - 0.055)


def _value_noise(h, w, cells, rng):
    coarse = rng.random((cells + 1, cells + 1)).astype(np.float32)
    ys = np.linspace(0, cells, h, dtype=np.float32)
    xs = np.linspace(0, cells, w, dtype=np.float32)
    y0 = np.minimum(ys.astype(int), cells - 1)
    x0 = np.minimum(xs.astype(int), cells - 1)
    fy = (ys - y0)[:, None]
    fx = (xs - x0)[None, :]
    top = coarse[y0][:, x0] * (1 - fx) + coarse[y0][:, x0 + 1] * fx
    bottom = coarse[y0 + 1][:, x0] * (1 - fx) + coarse[y0 + 1][:, x0 + 1] * fx
    return top * (1 - fy) + bottom * fy


def edge_fade(alpha, seed=0):
    """Recorta a célula num contorno elíptico irregular (silhueta de ramo).

    Ramos cortados pelo quadro viram retas no cartão; com a máscara, o alpha scissor
    remove as agulhas de fora e o contorno fica orgânico.
    """
    h, w = alpha.shape
    rng = np.random.default_rng(seed)
    noise = 0.65 * _value_noise(h, w, 6, rng) + 0.35 * _value_noise(h, w, 24, rng)
    y = (np.arange(h, dtype=np.float32)[:, None] + 0.5) / h * 2.0 - 1.0
    x = (np.arange(w, dtype=np.float32)[None, :] + 0.5) / w * 2.0 - 1.0
    r = np.sqrt(x * x + y * y) * (0.78 + 0.44 * noise)
    t = np.clip((1.0 - r) / 0.3, 0.0, 1.0)
    return alpha * (t * t * (3.0 - 2.0 * t))


def bleed(rgb, alpha, iterations: int = 24) -> np.ndarray:
    """Espalha a cor dos pixels cobertos para os vazios (evita bordas escuras nos mipmaps)."""
    rgb = rgb.copy()
    known = alpha > 0.5
    for _ in range(iterations):
        if known.all():
            break
        acc = np.zeros_like(rgb)
        cnt = np.zeros(known.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                k = np.roll(np.roll(known, dy, 0), dx, 1)
                c = np.roll(np.roll(rgb, dy, 0), dx, 1)
                acc += c * k[..., None]
                cnt += k
        grow = (~known) & (cnt > 0)
        rgb[grow] = acc[grow] / cnt[grow][..., None]
        known = known | grow
    rgb[~known] = rgb[known].mean(axis=0) if known.any() else 0.5
    return rgb


def save_png(path: str, rgb, alpha=None) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = np.clip(rgb, 0.0, 1.0)
    if alpha is not None:
        data = np.concatenate([data, np.clip(alpha, 0.0, 1.0)[..., None]], axis=-1)
    img = Image.fromarray((data * 255.0 + 0.5).astype(np.uint8))
    img.save(path, optimize=True)


def deg(x: float) -> float:
    return math.radians(x)
