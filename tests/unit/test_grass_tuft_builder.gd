extends "res://tests/framework/test_case.gd"


func test_triangle_budget_and_colors() -> void:
	var base := Color(0.1, 0.2, 0.05)
	var tip := Color(0.4, 0.6, 0.1)
	var mesh := GrassTuftBuilder.build(7, 0.5, 0.2, base, tip, 3)
	var arrays := mesh.surface_get_arrays(0)
	var tris := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var per_blade := GrassTuftBuilder.SEGMENTS * 2 + 1
	assert_eq(tris, 7 * per_blade, "triângulos por tufo")
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		# Cor clareia com a altura (base escura → ponta clara).
		# Cores por vértice ficam em 8 bits: tolerância de ~1/255 por canal.
		if vertices[i].y < 0.001:
			var diff := absf(colors[i].r - base.r) + absf(colors[i].g - base.g)
			assert_true(diff < 0.02, "base escura")


func test_size_limits_and_determinism() -> void:
	var a := GrassTuftBuilder.build(5, 0.6, 0.25, Color.BLACK, Color.WHITE, 9)
	var b := GrassTuftBuilder.build(5, 0.6, 0.25, Color.BLACK, Color.WHITE, 9)
	assert_eq(a.get_faces(), b.get_faces())
	var aabb := a.get_aabb()
	assert_true(aabb.position.y >= -0.001)
	assert_true(aabb.end.y <= 0.6 * 1.1, "altura máxima: %s" % aabb.end.y)


func test_material_is_applied() -> void:
	var mat := StandardMaterial3D.new()
	var mesh := GrassTuftBuilder.build(3, 0.5, 0.2, Color.BLACK, Color.WHITE, 1, mat)
	assert_eq(mesh.surface_get_material(0), mat)
