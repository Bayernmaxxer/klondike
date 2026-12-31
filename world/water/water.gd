class_name Water
extends MeshInstance3D
## Wasserband entlang des Bachs. Farbe.r = Tiefe, UV.x quer, UV.y in Fließrichtung.

const HALF_WIDTH := 9.0


func build(shape: CreekShape, extent: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 3.0
	var rows := int(2.0 * extent / step)
	var columns := 8
	for row in rows + 1:
		var z := -extent + row * step
		var center := shape.creek_x(z)
		for column in columns + 1:
			var x := center + lerpf(-HALF_WIDTH, HALF_WIDTH, float(column) / columns)
			var depth := shape.water_height(z) - shape.height(x, z)
			tool.set_color(Color(clampf(depth, 0.0, 1.0), clampf(1.0 + depth * 4.0, 0.0, 1.0), 0))
			tool.set_uv(Vector2(x - center, z))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(x, shape.water_height(z), z))
	for row in rows:
		for column in columns:
			var i := row * (columns + 1) + column
			for k: int in [i, i + 1, i + columns + 1, i + 1, i + columns + 2, i + columns + 1]:
				tool.add_index(k)
	mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/water/water.gdshader")
	material.set_shader_parameter("waves", preload("res://assets/nature/ground_gravel_n.png"))
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
