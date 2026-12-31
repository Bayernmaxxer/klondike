class_name Scatter
extends RefCounted
## Verteilt Bäume und Felsen, bei gleicher Startzahl immer gleich.


static func trees(shape: CreekShape, extent: float, attempts: int, scatter_seed: int, inner := 0.0) -> Array[Transform3D]:
	var random := RandomNumberGenerator.new()
	random.seed = scatter_seed
	var result: Array[Transform3D] = []
	for i in attempts:
		var x := random.randf_range(-extent, extent)
		var z := random.randf_range(-extent, extent)
		var size := random.randf_range(0.7, 1.25)
		var turn := random.randf_range(0.0, TAU)
		var chance := random.randf()
		if maxf(absf(x), absf(z)) < inner or chance > shape.forest(x, z):
			continue
		var y := shape.height(x, z)
		if y > 150.0:
			continue
		result.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, y - 0.1, z)))
	return result


static func rocks(shape: CreekShape, extent: float, count: int, scatter_seed: int) -> Array[Transform3D]:
	var random := RandomNumberGenerator.new()
	random.seed = scatter_seed
	var result: Array[Transform3D] = []
	for i in count:
		var z := random.randf_range(-extent, extent)
		var x := shape.creek_x(z) + random.randfn(0.0, 6.0)
		x = clampf(x, shape.creek_x(z) - 29.0, shape.creek_x(z) + 29.0)
		var size := 0.35 + 1.9 * pow(random.randf(), 3.0)
		var turn := Basis(Vector3.UP, random.randf_range(0.0, TAU))
		result.append(Transform3D(turn.scaled(Vector3.ONE * size), Vector3(x, shape.height(x, z) - 0.12 * size, z)))
	return result
