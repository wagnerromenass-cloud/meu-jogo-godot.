class_name GroundMaskBuilder
extends RefCounted
## Máscara de copas pré-calculada para o shader do terreno (terrain_forest.gdshader): R = quanto
## o chão está coberto por árvores (0..1). Sob as copas o chão vira agulhas e escurece — a
## oclusão "cozida" do terreno (ADR-0004 §5). Calculada uma vez por área (Fase 2: por chunk).


## Gera a máscara de `rect` (x, z) com `resolution` pixels de lado. Cada árvore é um disco suave
## de raio `crown_radius × escala` (a escala vem do transform da instância).
static func build(
	transforms: Array[Transform3D], crown_radius: float, rect: Rect2, resolution: int
) -> Image:
	var size := maxi(resolution, 2)
	var data := PackedFloat32Array()
	data.resize(size * size)
	var px := rect.size.x / float(size)
	var pz := rect.size.y / float(size)
	for t in transforms:
		var r := crown_radius * t.basis.get_scale().y
		if r <= 0.0:
			continue
		var cx := (t.origin.x - rect.position.x) / px
		var cz := (t.origin.z - rect.position.y) / pz
		var rx := r / px
		var rz := r / pz
		var x0 := maxi(int(floorf(cx - rx)), 0)
		var x1 := mini(int(ceilf(cx + rx)), size - 1)
		var z0 := maxi(int(floorf(cz - rz)), 0)
		var z1 := mini(int(ceilf(cz + rz)), size - 1)
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var dx := (float(x) + 0.5 - cx) / rx
				var dz := (float(z) + 0.5 - cz) / rz
				var d := sqrt(dx * dx + dz * dz)
				if d < 1.0:
					var v := 1.0 - smoothstep(0.1, 1.0, d)
					var i := z * size + x
					data[i] = 1.0 - (1.0 - data[i]) * (1.0 - v)
	var img := Image.create_empty(size, size, false, Image.FORMAT_L8)
	for z in size:
		for x in size:
			var v := clampf(data[z * size + x], 0.0, 1.0)
			img.set_pixel(x, z, Color(v, v, v))
	return img


## Valor da máscara (0..1) num ponto do mundo — para testes e consultas de gameplay.
static func sample(img: Image, rect: Rect2, point: Vector2) -> float:
	var u := (point.x - rect.position.x) / rect.size.x
	var v := (point.y - rect.position.y) / rect.size.y
	if u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0:
		return 0.0
	var x := clampi(int(u * img.get_width()), 0, img.get_width() - 1)
	var z := clampi(int(v * img.get_height()), 0, img.get_height() - 1)
	return img.get_pixel(x, z).r
