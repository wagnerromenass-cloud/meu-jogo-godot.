#!/usr/bin/env python3
"""Configura as texturas 3D de assets/third_party para celular (rodar após importar no Godot).

- compress/mode=2 (VRAM: ETC2/ASTC no Android), mipmaps ligados;
- arquivos de normal map (nome contém "normal") com compress/normal_map=1;
- texturas recortadas (folhas, flores, grama) preservam a cobertura do alpha test nos mipmaps.
Idempotente. Uso: python3 tools/configure_texture_imports.py && godot --headless --import
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "third_party"
CUTOUT = ("leaf", "leaves", "flower", "grass")


def configure(path: pathlib.Path) -> bool:
    text = path.read_text()
    name = path.name.lower()
    values = {"compress/mode": "2", "mipmaps/generate": "true"}
    if "normal" in name:
        values["compress/normal_map"] = "1"
    if any(word in name for word in CUTOUT):
        values["mipmaps/preserve_alpha_test_coverage"] = "true"
    new = text
    for key, value in values.items():
        new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.M)
    if new != text:
        path.write_text(new)
        return True
    return False


def main() -> int:
    changed = 0
    for imp in sorted(ROOT.rglob("*.import")):
        if imp.name.endswith((".png.import", ".jpg.import")) and 'importer="texture"' in imp.read_text():
            changed += configure(imp)
    print(f"texturas reconfiguradas: {changed}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
