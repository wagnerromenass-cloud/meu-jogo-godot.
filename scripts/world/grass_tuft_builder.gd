class_name GrassTuftBuilder
extends RefCounted
## Gera um tufo de grama leve (lâminas afiladas e curvadas, ~3 triângulos cada) para o tapete
## denso perto do jogador. Cor por vértice (base escura → ponta clara); normais puxadas para
## cima para iluminação macia e uniforme (truque comum de grama estilizada).

const SEGMENTS := 1


static func build(
	blades: int,
	height: float,
	radius: float,
	base_color: Color,
	tip_color: Color,
	seed_value: int = 1,
	material: Material = null
) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * radius
		var base := Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var facing := rng.randf() * TAU
		var side := Vector3(cos(facing), 0.0, sin(facing))
		var lean := Vector3(-side.z, 0.0, side.x) * rng.randf_range(0.15, 0.45)
		var h := height * rng.randf_range(0.6, 1.0)
		var w := height * rng.randf_range(0.05, 0.08)
		_blade(st, base, side, lean, h, w, base_color, tip_color)
	st.index()
	var mesh := st.commit()
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh


static func _blade(
	st: SurfaceTool,
	base: Vector3,
	side: Vector3,
	lean: Vector3,
	h: float,
	w: float,
	base_color: Color,
	tip_color: Color
) -> void:
	var normal := (side.cross(Vector3.UP).normalized() * 0.3 + Vector3.UP).normalized()
	var points: Array[Vector3] = []
	var colors: Array[Color] = []
	for s in SEGMENTS + 1:
		var t := float(s) / SEGMENTS
		var center := base + Vector3.UP * h * t + lean * h * t * t
		var half := w * (1.0 - t * 0.85)
		points.append(center - side * half)
		points.append(center + side * half)
		colors.append(base_color.lerp(tip_color, t))
		colors.append(base_color.lerp(tip_color, t))
	var tip := base + Vector3.UP * h * 1.08 + lean * h * 1.15
	# Faixas (2 triângulos por segmento) + ponta (1 triângulo).
	points.append(tip)
	colors.append(tip_color)
	var tip_index := points.size() - 1
	for s in SEGMENTS:
		var i := s * 2
		_tri(st, normal, points, colors, [i, i + 1, i + 2])
		_tri(st, normal, points, colors, [i + 1, i + 3, i + 2])
	var last := SEGMENTS * 2
	_tri(st, normal, points, colors, [last, last + 1, tip_index])


static func _tri(
	st: SurfaceTool, normal: Vector3, points: Array[Vector3], colors: Array[Color], ids: Array
) -> void:
	for k: int in ids:
		st.set_normal(normal)
		st.set_color(colors[k])
		st.set_uv(Vector2(0.5, 1.0 - points[k].y))
		st.add_vertex(points[k])
