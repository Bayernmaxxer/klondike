extends GutTest

var shape := CreekShape.new()


func test_trees_are_repeatable_and_stay_dry() -> void:
	var first := Scatter.trees(shape, 200.0, 400, 7)
	var second := Scatter.trees(shape, 200.0, 400, 7)
	assert_eq(first, second)
	assert_gt(first.size(), 100)
	for tree: Transform3D in first:
		var p := tree.origin
		assert_gt(absf(p.x - shape.creek_x(p.z)), 10.0)
		assert_between(p.x, -200.0, 200.0)


func test_rocks_lie_near_the_creek() -> void:
	var rocks := Scatter.rocks(shape, 200.0, 80, 3)
	assert_eq(rocks.size(), 80)
	for rock: Transform3D in rocks:
		assert_lt(absf(rock.origin.x - shape.creek_x(rock.origin.z)), 30.0)
