"""Prepara plantas e objetos naturais do Poly Haven (CC0) para o celular.

Uso (Python do venv do Blender):
  python tools/art/nature_assets.py <cache_polyhaven> <pasta_assets> [id ...]

Para cada asset de ASSETS: recentra cada variante na base, reduz para o orçamento do LOD0 e do LOD1
(docs/ART_STANDARDS.md §2), exporta `<id>.glb` com objetos `<id>_v<n>_lod0/1` e grava as texturas
1k: `<id>_albedo.png` (com transparência nas plantas), `<id>_normal.png`, `<id>_orm.png`.
Escreve `<id>/<id>_meta.json` com variantes, triângulos e alturas.
"""

import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import artlib  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from PIL import Image  # noqa: E402

# id: (tipo, objetos a usar (None = todos), máx. variantes, triângulos LOD0, LOD1, categoria)
ASSETS = {
    "fern_02": ("plant", None, 3, 600, 160, "vegetation"),
    "shrub_02": ("plant", None, 3, 1500, 400, "vegetation"),
    "shrub_04": ("plant", None, 2, 1500, 400, "vegetation"),
    "nettle_plant": ("plant", None, 2, 800, 200, "vegetation"),
    "weed_plant_02": ("plant", None, 2, 600, 160, "vegetation"),
    "dandelion_01": ("plant", None, 2, 600, 160, "vegetation"),
    "rock_moss_set_01": ("solid", None, 4, 1500, 400, "rocks"),
    "rock_moss_set_02": ("solid", None, 3, 1500, 400, "rocks"),
    "stone_01": ("solid", None, 1, 1200, 300, "rocks"),
    "tree_stump_01": ("solid", None, 1, 1500, 400, "vegetation"),
    "tree_stump_02": ("solid", None, 1, 1500, 400, "vegetation"),
    "dead_tree_trunk": ("solid", None, 1, 1500, 400, "vegetation"),
    "dry_branches_medium_01": ("solid", None, 3, 600, 160, "vegetation"),
}
TEX_SIZE = 1024


def log(msg: str) -> None:
    print(f"[nature] {msg}", flush=True)


def recenter(obj) -> float:
    """Leva a base do objeto para a origem (centro XY da parte de baixo). Retorna a altura."""
    me = obj.data
    me.transform(obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    zmin = float(co[:, 2].min())
    low = co[co[:, 2] < zmin + max(0.05, 0.15 * (co[:, 2].max() - zmin))]
    base = Vector((float(low[:, 0].mean()), float(low[:, 1].mean()), zmin))
    me.transform(Matrix.Translation(-base))
    return float(co[:, 2].max() - zmin)


def textures(asset_id: str, src: str, dst: str, kind: str) -> None:
    tex = os.path.join(src, "textures")

    def load(name: str):
        path = os.path.join(tex, f"{asset_id}_{name}_1k.jpg")
        return Image.open(path).convert("RGB").resize((TEX_SIZE, TEX_SIZE), Image.LANCZOS)

    albedo = load("diff")
    if kind == "plant":
        alpha_path = os.path.join(src, f"{asset_id}_alpha_1k.jpg")
        alpha = Image.open(alpha_path).convert("L").resize((TEX_SIZE, TEX_SIZE), Image.LANCZOS)
        rgb = np.asarray(albedo, np.float32) / 255.0
        a = np.asarray(alpha, np.float32) / 255.0
        rgb = artlib.bleed(rgb, a, 16)
        artlib.save_png(os.path.join(dst, f"{asset_id}_albedo.png"), rgb, a)
    else:
        albedo.save(os.path.join(dst, f"{asset_id}_albedo.png"), optimize=True)
    load("nor_gl").save(os.path.join(dst, f"{asset_id}_normal.png"), optimize=True)
    if os.path.exists(os.path.join(tex, f"{asset_id}_arm_1k.jpg")):
        orm = load("arm")
    else:
        # Sem "arm": oclusão 1, rugosidade do mapa "rough", metal 0.
        rough = np.asarray(load("rough"), np.uint8)[..., 0]
        ones = np.full_like(rough, 255)
        orm = Image.fromarray(np.stack([ones, rough, np.zeros_like(rough)], axis=-1))
    orm.save(os.path.join(dst, f"{asset_id}_orm.png"), optimize=True)


def process(asset_id: str, cache: str, out_root: str) -> dict:
    kind, names, max_variants, tri0, tri1, category = ASSETS[asset_id]
    src = os.path.join(cache, asset_id)
    gltf = os.path.join(src, f"{asset_id}_1k.gltf")
    dst = os.path.join(out_root, category, asset_id)
    os.makedirs(dst, exist_ok=True)
    artlib.reset_scene()
    objs = artlib.import_gltf(gltf)
    if names:
        objs = [o for o in objs if o.name in names]
    # Variantes com mais triângulos primeiro (mais detalhe para reduzir), no máximo max_variants.
    objs.sort(key=lambda o: -artlib.tri_count(o))
    objs = objs[:max_variants]
    material = objs[0].active_material
    exported, meta = [], {"id": asset_id, "kind": kind, "variants": []}
    for i, obj in enumerate(objs):
        height = recenter(obj)
        original = artlib.tri_count(obj)
        artlib.decimate(obj, tri0)
        lod1 = obj.copy()
        lod1.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(lod1)
        artlib.decimate(lod1, tri1)
        obj.name = f"{asset_id}_v{i}_lod0"
        lod1.name = f"{asset_id}_v{i}_lod1"
        for o in (obj, lod1):
            o.data.materials.clear()
            o.data.materials.append(material)
            for attr in list(o.data.color_attributes):
                o.data.color_attributes.remove(attr)
        exported += [obj, lod1]
        meta["variants"].append(
            {
                "height": round(height, 3),
                "triangles_source": original,
                "triangles": [artlib.tri_count(obj), artlib.tri_count(lod1)],
            }
        )
    material.name = asset_id
    artlib.select_only(exported)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(dst, f"{asset_id}.glb"),
        export_format="GLB",
        use_selection=True,
        export_image_format="NONE",
        export_normals=True,
        export_yup=True,
        export_apply=True,
        export_animations=False,
    )
    textures(asset_id, src, dst, kind)
    with open(os.path.join(dst, f"{asset_id}_meta.json"), "w") as fh:
        json.dump(meta, fh, indent=2)
    log(f"{asset_id}: {[v['triangles'] for v in meta['variants']]}")
    return meta


def main() -> int:
    args = sys.argv[1:]
    cache, out_root = args[0], args[1]
    ids = args[2:] or list(ASSETS)
    for asset_id in ids:
        process(asset_id, cache, out_root)
    return 0


if __name__ == "__main__":
    sys.exit(main())
