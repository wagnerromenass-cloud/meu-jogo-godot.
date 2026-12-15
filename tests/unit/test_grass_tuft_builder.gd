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


func _rects() -> Array[Rect2]:
	var r: Array[Rect2] = [Rect2(0.1, 0.1, 0.05, 0.4), Rect2(0.5, 0.2, 0.04, 0.5)]
	return r


func test_photo_tuft_budget_uvs_and_weights() -> void:
	var mesh := GrassTuftBuilder.build_photo(12, 0.6, 0.2, _rects(), 3)
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert_eq(verts.size() / 3, 48, "12 folhas × 4 triângulos (orçamento ≤ 60)")
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for uv in uvs:
		var inside := false
		for r in _rects():
			inside = inside or r.grow(0.0001).has_point(uv)
		assert_true(inside, "UV dentro de uma folha do atlas: %s" % uv)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in verts.size():
		if verts[i].y < 0.001:
			assert_almost_eq(colors[i].g, 0.0, 0.01, "base não balança")
	var top := 0.0
	for c in colors:
		top = maxf(top, c.g)
	assert_almost_eq(top, 1.0, 0.01, "ponta com peso total de vento")


func test_photo_tuft_is_deterministic() -> void:
	var a := GrassTuftBuilder.build_photo(8, 0.5, 0.2, _rects(), 7).surface_get_arrays(0)
	var b := GrassTuftBuilder.build_photo(8, 0.5, 0.2, _rects(), 7).surface_get_arrays(0)
	assert_eq(a[Mesh.ARRAY_VERTEX], b[Mesh.ARRAY_VERTEX])


func test_clump_is_three_crossed_cards() -> void:
	var rect := Rect2(0.2, 0.1, 0.26, 0.42)
	var mesh := GrassTuftBuilder.build_clump(0.8, rect, 2.0, 1)
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_eq(verts.size() / 3, 6)
	var aabb := mesh.get_aabb()
	assert_almost_eq(aabb.size.y, 0.8, 0.001)
	# Largura = altura × proporção do retângulo × proporção do atlas (1024×512 → 2).
	var expected := 0.8 * 0.26 / 0.42 * 2.0
	assert_true(maxf(aabb.size.x, aabb.size.z) <= expected + 0.001)
	assert_true(maxf(aabb.size.x, aabb.size.z) >= expected * 0.85)
