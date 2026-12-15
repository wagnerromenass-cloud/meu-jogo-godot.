class_name TerrainMeshBuilder
extends RefCounted
## Gera malhas em grade e formas de colisão a partir de um TerrainGenerator.
## Malha com UV = coordenadas do mundo (x, z) e tangentes para o normal map do shader.


## Grade cobrindo `rect` (x, z) com `spacing` metros. `hole` (opcional) remove as células
## totalmente dentro dele (usado pelo cenário de fundo, por baixo da área jogável).
static func build_mesh(
	generator: TerrainGenerator, rect: Rect2, spacing: float, hole: Rect2 = Rect2()
) -> ArrayMesh:
	var cols := int(roundf(rect.size.x / spacing)) + 1
	var rows := int(roundf(rect.size.y / spacing)) + 1
	var count := cols * rows
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	vertices.resize(count)
	normals.resize(count)
	tangents.resize(count * 4)
	uvs.resize(count)
	for row in rows:
		for col in cols:
			var i := row * cols + col
			var x := rect.position.x + col * spacing
			var z := rect.position.y + row * spacing
			var n := generator.normal_at(x, z)
			vertices[i] = Vector3(x, generator.height_at(x, z), z)
			normals[i] = n
			uvs[i] = Vector2(x, z)
			var t := Vector3(1, 0, 0).slide(n).normalized()
			tangents[i * 4] = t.x
			tangents[i * 4 + 1] = t.y
			tangents[i * 4 + 2] = t.z
			tangents[i * 4 + 3] = -1.0
	var indices := PackedInt32Array()
	var has_hole := hole.has_area()
	for row in rows - 1:
		for col in cols - 1:
			if has_hole:
				var cell := Rect2(
					rect.position + Vector2(col, row) * spacing, Vector2(spacing, spacing)
				)
				if hole.encloses(cell):
					continue
			var a := row * cols + col
			var b := a + 1
			var c := a + cols
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Altura da malha de `build_mesh` (grade de `spacing` m a partir de `origin`) num ponto: segue
## os mesmos dois triângulos por célula, então coincide com o que se vê, não com o terreno exato.
static func mesh_height_at(
	generator: TerrainGenerator, origin: Vector2, spacing: float, x: float, z: float
) -> float:
	var gx := (x - origin.x) / spacing
	var gz := (z - origin.y) / spacing
	var col := floorf(gx)
	var row := floorf(gz)
	var fx := gx - col
	var fz := gz - row
	var x0 := origin.x + col * spacing
	var z0 := origin.y + row * spacing
	var hb := generator.height_at(x0 + spacing, z0)
	var hc := generator.height_at(x0, z0 + spacing)
	if fx + fz <= 1.0:
		var ha := generator.height_at(x0, z0)
		return ha + (hb - ha) * fx + (hc - ha) * fz
	var hd := generator.height_at(x0 + spacing, z0 + spacing)
	return hd + (hc - hd) * (1.0 - fx) + (hb - hd) * (1.0 - fz)


## HeightMapShape3D da área quadrada `size` centrada em `center` (x, z), resolução 1 m por amostra
## multiplicada por `spacing` (o nó dono deve ter escala (spacing, 1, spacing)).
static func build_collision(
	generator: TerrainGenerator, center: Vector2, size: float, spacing: float
) -> HeightMapShape3D:
	var samples := int(roundf(size / spacing)) + 1
	var data := PackedFloat32Array()
	data.resize(samples * samples)
	var origin := center - Vector2(size, size) * 0.5
	for row in samples:
		for col in samples:
			data[row * samples + col] = generator.height_at(
				origin.x + col * spacing, origin.y + row * spacing
			)
	var shape := HeightMapShape3D.new()
	shape.map_width = samples
	shape.map_depth = samples
	shape.map_data = data
	return shape
