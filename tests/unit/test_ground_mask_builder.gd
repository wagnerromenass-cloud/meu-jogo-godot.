extends "res://tests/framework/test_case.gd"

const RECT := Rect2(-32.0, -32.0, 64.0, 64.0)


func _tree(x: float, z: float, scale: float = 1.0) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * scale), Vector3(x, 0.0, z))


func test_cover_under_tree_and_open_elsewhere() -> void:
	var trees: Array[Transform3D] = [_tree(0.0, 0.0)]
	var img := GroundMaskBuilder.build(trees, 4.0, RECT, 64)
	assert_true(GroundMaskBuilder.sample(img, RECT, Vector2(0.0, 0.0)) > 0.9, "sob a copa")
	assert_true(GroundMaskBuilder.sample(img, RECT, Vector2(10.0, 0.0)) < 0.01, "fora da copa")


func test_scale_grows_the_crown() -> void:
	var small: Array[Transform3D] = [_tree(0.0, 0.0, 1.0)]
	var big: Array[Transform3D] = [_tree(0.0, 0.0, 2.0)]
	var p := Vector2(5.0, 0.0)
	var a := GroundMaskBuilder.sample(GroundMaskBuilder.build(small, 4.0, RECT, 64), RECT, p)
	var b := GroundMaskBuilder.sample(GroundMaskBuilder.build(big, 4.0, RECT, 64), RECT, p)
	assert_true(b > a + 0.2, "copa maior cobre mais longe (%.2f > %.2f)" % [b, a])


func test_overlapping_trees_accumulate_without_passing_one() -> void:
	var one: Array[Transform3D] = [_tree(0.0, 0.0)]
	var two: Array[Transform3D] = [_tree(0.0, 0.0), _tree(2.0, 0.0)]
	var p := Vector2(3.0, 0.0)
	var a := GroundMaskBuilder.sample(GroundMaskBuilder.build(one, 4.0, RECT, 64), RECT, p)
	var b := GroundMaskBuilder.sample(GroundMaskBuilder.build(two, 4.0, RECT, 64), RECT, p)
	assert_true(b > a, "duas copas cobrem mais")
	assert_true(b <= 1.0)


func test_outside_rect_is_zero_and_trees_outside_are_clipped() -> void:
	var trees: Array[Transform3D] = [_tree(31.0, 31.0), _tree(100.0, 100.0)]
	var img := GroundMaskBuilder.build(trees, 4.0, RECT, 64)
	assert_eq(GroundMaskBuilder.sample(img, RECT, Vector2(50.0, 0.0)), 0.0)
	assert_true(GroundMaskBuilder.sample(img, RECT, Vector2(31.0, 31.0)) > 0.5)
