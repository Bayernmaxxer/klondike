class_name Water
extends MeshInstance3D
## Wasserband entlang eines Bachs oder Flusses. Farbe.r = Tiefe, UV.x quer, UV.y in Fließrichtung.

## `path` ist ein Eintrag aus RegionData.waters: Punkte (x, z, Wasserhöhe, Einblendung) flussabwärts.
func build(data: RegionData, path: Dictionary, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array = path["points"]
	var half_width: float = path["half_width"]
	var rows := points.size() - 1
	var columns := 8 if half_width < 20.0 else 16
	var along := 0.0
	for row in rows + 1:
		var point: Array = points[row]
		var before: Array = points[maxi(row - 1, 0)]
		var after: Array = points[mini(row + 1, rows)]
		var center := Vector2(point[0], point[1])
		var flow := (Vector2(after[0], after[1]) - Vector2(before[0], before[1])).normalized()
		var across := Vector2(flow.y, -flow.x)
		along += center.distance_to(Vector2(before[0], before[1]))
		for column in columns + 1:
			var offset := lerpf(-half_width, half_width, float(column) / columns)
			var spot := center + across * offset
			var depth: float = point[2] - data.height_at(spot.x, spot.y)
			tool.set_color(Color(clampf(depth, 0.0, 1.0), clampf(1.0 + depth * 4.0, 0.0, 1.0) * point[3], 0))
			tool.set_uv(Vector2(offset, along))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(spot.x, point[2], spot.y))
	for row in rows:
		for column in columns:
			var i := row * (columns + 1) + column
			for k: int in [i, i + 1, i + columns + 1, i + 1, i + columns + 2, i + columns + 1]:
				tool.add_index(k)
	mesh = tool.commit()
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
