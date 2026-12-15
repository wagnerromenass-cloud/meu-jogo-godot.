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


## Tufo realista: folhas fotográficas do atlas (`rects` em UV, uma folha por retângulo), cada uma
## com 2 segmentos curvados (4 triângulos). Cor de vértice: R = oclusão (base escura),
## G = peso do vento (0 na base, 1 na ponta) — o formato de ART_STANDARDS §2.
static func build_photo(
	blades: int,
	height: float,
	radius: float,
	rects: Array[Rect2],
	seed_value: int = 1,
	material: Material = null
) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var rect := rects[rng.randi() % rects.size()]
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * radius
		var base := Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var facing := rng.randf() * TAU
		var side := Vector3(cos(facing), 0.0, sin(facing))
		var out := Vector3(-side.z, 0.0, side.x)
		var h := height * rng.randf_range(0.65, 1.0) * clampf(rect.size.y * 1.6, 0.6, 1.2)
		var w := h * rect.size.x / maxf(rect.size.y, 0.01)
		var bend := rng.randf_range(0.1, 0.4)
		_photo_blade(st, base, side, out * bend * h, h, w, rect)
	var mesh := st.commit()
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh


## Touceira em cartões: 3 quads em estrela (6 triângulos) com a foto de uma touceira inteira.
static func build_clump(
	height: float, rect: Rect2, atlas_aspect: float, seed_value: int = 1, material: Material = null
) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := height * rect.size.x / maxf(rect.size.y, 0.01) * atlas_aspect
	var start := rng.randf() * PI
	for k in 3:
		var a := start + float(k) * PI / 3.0
		var side := Vector3(cos(a), 0.0, sin(a))
		_quad(st, side * width * 0.5, height, rect)
	var mesh := st.commit()
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh


static func _photo_blade(
	st: SurfaceTool, base: Vector3, side: Vector3, lean: Vector3, h: float, w: float, rect: Rect2
) -> void:
	var normal := (Vector3.UP * 0.8 + side.cross(Vector3.UP).normalized() * 0.2).normalized()
	var rows: Array[Vector3] = []
	for s in 3:
		var t := float(s) / 2.0
		rows.append(base + Vector3.UP * h * t + lean * t * t)
	for s in 2:
		var t0 := float(s) / 2.0
		var t1 := float(s + 1) / 2.0
		var a := rows[s] - side * w * 0.5
		var b := rows[s] + side * w * 0.5
		var c := rows[s + 1] - side * w * 0.5
		var d := rows[s + 1] + side * w * 0.5
		var uv_a := Vector2(rect.position.x, rect.end.y - rect.size.y * t0)
		var uv_b := Vector2(rect.end.x, rect.end.y - rect.size.y * t0)
		var uv_c := Vector2(rect.position.x, rect.end.y - rect.size.y * t1)
		var uv_d := Vector2(rect.end.x, rect.end.y - rect.size.y * t1)
		_vert(st, a, uv_a, normal, t0)
		_vert(st, b, uv_b, normal, t0)
		_vert(st, c, uv_c, normal, t1)
		_vert(st, b, uv_b, normal, t0)
		_vert(st, d, uv_d, normal, t1)
		_vert(st, c, uv_c, normal, t1)


static func _quad(st: SurfaceTool, half: Vector3, height: float, rect: Rect2) -> void:
	var normal := Vector3.UP
	var top := Vector3.UP * height
	var p := [-half, half, -half + top, half + top]
	var uv := [
		Vector2(rect.position.x, rect.end.y),
		Vector2(rect.end.x, rect.end.y),
		Vector2(rect.position.x, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
	]
	var t := [0.0, 0.0, 1.0, 1.0]
	for k: int in [0, 1, 2, 1, 3, 2]:
		_vert(st, p[k], uv[k], normal, t[k])


static func _vert(st: SurfaceTool, p: Vector3, uv: Vector2, normal: Vector3, t: float) -> void:
	st.set_normal(normal)
	st.set_color(Color(lerpf(0.5, 1.0, t), t, 0.0, 1.0))
	st.set_uv(uv)
	st.add_vertex(p)
