extends "res://tests/framework/test_case.gd"

const CONFIG := preload("res://data/world/terrain_sample.tres")

var _gen: TerrainGenerator


func before_each() -> void:
	_gen = TerrainGenerator.new(CONFIG)


func test_grid_vertex_and_triangle_counts() -> void:
	var mesh := TerrainMeshBuilder.build_mesh(_gen, Rect2(0, 0, 8, 4), 1.0)
	var arrays := mesh.surface_get_arrays(0)
	assert_eq((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 9 * 5)
	assert_eq((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 8 * 4 * 6)
	assert_eq((arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size(), 9 * 5 * 4)


func test_vertices_follow_height_and_uv_is_world_xz() -> void:
	var mesh := TerrainMeshBuilder.build_mesh(_gen, Rect2(-3, 5, 6, 6), 2.0)
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in vertices.size():
		var v := vertices[i]
		assert_almost_eq(v.y, _gen.height_at(v.x, v.z), 0.0001)
		assert_eq(uvs[i], Vector2(v.x, v.z))


func test_triangles_face_up() -> void:
	var mesh := TerrainMeshBuilder.build_mesh(_gen, Rect2(0, 0, 4, 4), 1.0)
	var faces := mesh.get_faces()
	# Godot usa ordem horária como frente: normal = (b - a) x (c - a) aponta para baixo.
	var n := (faces[1] - faces[0]).cross(faces[2] - faces[0])
	assert_true(n.y < 0.0, "ordem dos vértices compatível com cull_back")


func test_hole_removes_inner_cells() -> void:
	var full := TerrainMeshBuilder.build_mesh(_gen, Rect2(0, 0, 10, 10), 1.0)
	var holed := TerrainMeshBuilder.build_mesh(_gen, Rect2(0, 0, 10, 10), 1.0, Rect2(2, 2, 4, 4))
	var full_tris := (full.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var holed_tris := (holed.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_eq(full_tris - holed_tris, 4 * 4 * 2)


func test_collision_matches_heights() -> void:
	var shape := TerrainMeshBuilder.build_collision(_gen, Vector2(4, 4), 8.0, 1.0)
	assert_eq(shape.map_width, 9)
	assert_eq(shape.map_depth, 9)
	# Amostra (col 3, row 5) = ponto (0 + 3, 0 + 5).
	assert_almost_eq(shape.map_data[5 * 9 + 3], _gen.height_at(3.0, 5.0), 0.0001)


func test_mesh_height_matches_triangles_of_coarse_grid() -> void:
	var rect := Rect2(-450, -450, 900, 900)
	var spacing := 12.0
	var mesh := TerrainMeshBuilder.build_mesh(_gen, rect, spacing)
	var faces := mesh.get_faces()
	# O centróide de cada triângulo amostrado deve cair na própria face (plano dos 3 vértices).
	for t in range(0, faces.size(), 3 * 997):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		var p := (a + b + c) / 3.0
		var h := TerrainMeshBuilder.mesh_height_at(_gen, rect.position, spacing, p.x, p.z)
		assert_almost_eq(h, p.y, 0.01)
	# Nos vértices, coincide com o terreno exato.
	var corner := rect.position + Vector2(spacing, spacing) * 10.0
	assert_almost_eq(
		TerrainMeshBuilder.mesh_height_at(_gen, rect.position, spacing, corner.x, corner.y),
		_gen.height_at(corner.x, corner.y),
		0.001
	)
