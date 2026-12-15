#!/usr/bin/env python3
"""Configura as texturas 3D do jogo para celular (rodar após importar no Godot).

Pastas: assets/third_party, assets/models e assets/textures.
- compress/mode=2 (VRAM: ETC2/ASTC no Android), mipmaps ligados;
- arquivos de normal map (nome contém "normal") com compress/normal_map=1;
- mapas empacotados (NRAO/ORM) com compress/normal_map=2: são dados lineares, não normal maps;
- texturas recortadas (folhas, flores, grama, plantas, atlas de impostor) preservam a cobertura
  do alpha test nos mipmaps.
Modelos .glb de assets/models (LODs feitos à mão em tools/art): sem LOD automático (estraga os
cartões com alfa) e sem animação.
Idempotente. Uso: python3 tools/configure_texture_imports.py && godot --headless --import
"""
import pathlib
import re
import sys

ASSETS = pathlib.Path(__file__).resolve().parent.parent / "assets"
ROOTS = (ASSETS / "third_party", ASSETS / "models", ASSETS / "textures")
CUTOUT = ("leaf", "leaves", "flower", "grass", "foliage", "impostor", "fern", "shrub",
          "nettle", "weed", "dandelion", "branches")
PACKED = ("_nrao", "_orm")


def configure(path: pathlib.Path) -> bool:
    text = path.read_text()
    name = path.name.lower()
    values = {"compress/mode": "2", "mipmaps/generate": "true"}
    if "normal" in name:
        values["compress/normal_map"] = "1"
    elif any(word in name for word in PACKED):
        values["compress/normal_map"] = "2"
    is_data = "normal" in name or any(word in name for word in PACKED)
    if not is_data and any(word in name for word in CUTOUT):
        values["mipmaps/preserve_alpha_test_coverage"] = "true"
    new = text
    for key, value in values.items():
        new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.M)
    if new != text:
        path.write_text(new)
        return True
    return False


def configure_model(path: pathlib.Path) -> bool:
    text = path.read_text()
    new = text
    for key, value in {"meshes/generate_lods": "false", "animation/import": "false"}.items():
        new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.M)
    if new != text:
        path.write_text(new)
        return True
    return False


def main() -> int:
    changed = 0
    imports = [imp for root in ROOTS if root.is_dir() for imp in sorted(root.rglob("*.import"))]
    for imp in imports:
        if imp.name.endswith((".png.import", ".jpg.import")) and 'importer="texture"' in imp.read_text():
            changed += configure(imp)
    print(f"texturas reconfiguradas: {changed}")
    models = sorted((ASSETS / "models").rglob("*.glb.import"))
    print(f"modelos reconfigurados: {sum(configure_model(m) for m in models)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
