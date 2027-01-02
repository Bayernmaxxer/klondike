class_name Scenes
extends RefCounted
## Drehbuch: Vorspann und Kamerafahrten zu neuen Orten.

const WORDS := {
	"Goldbach": "Kaltes Wasser, schwarzer Sand",
	"Dawson City": "Eine Stadt aus Zelten, Brettern und Hoffnung",
	"Tr'ochëk": "Hier lebten Menschen, lange bevor jemand nach Gold fragte",
	"Eldorado-Mündung": "Wo zwei Bäche ihr Gold zusammentragen",
	"Oberer Eldorado": "Weiter oben wird das Tal still",
	"Westschlucht": "Hier hallt jeder Schritt",
	"Aussichtsgipfel": "Das ganze Land liegt dir zu Füßen",
	"Hochwiese": "Offener Himmel, frische Fährten",
	"Quelle des Goldbachs": "Hier fängt alles an",
	"Fort Halloran": "Hundert Stiefel, ein Takt",
	"Camp Garrett": "Weit weg von zu Hause weht ihre Fahne",
	"Winterlager am Steinbach": "Sie waren zuerst hier und haben nicht vor zu gehen",
	"Kratersee": "Hinter dem Pass liegt ein stilles, weißes Meer",
	"Sheep Camp": "Der letzte Ort mit Bäumen",
	"Die Waage": "Hier wird jede Last noch einmal gewogen",
	"Chilkoot-Pass": "Stufe um Stufe in den Himmel",
	"Eisstraße": "Ein Meer, auf dem man fahren kann",
	"Pauline Cove": "Zwei Welten an einem schmalen Streifen Land",
	"Tundrahöhe": "Kein Baum, kein Zaun, kein Ende",
	"Pressrücken": "Hier schiebt das Meer sein Eis zu Bergen auf",
	"Die offene Rinne": "Schwarzes Wasser mitten im Weiß",
	"Taiya-Schlucht": "Unter dem Eis redet der Fluss weiter",
}


## Vorspann eines neuen Spiels: Berge, Stadt, Bach, dann die Figur.
static func intro(region: CreekRegion, player_name: String) -> Array[Dictionary]:
	var here := region.player.global_position
	var forward := region.player.model.global_basis.z.normalized()
	var side := forward.cross(Vector3.UP)
	return [
		{"from": _over(region, -760, -640, 34), "to": _over(region, -640, -690, 22), "look_from": Vector3(200, 60, -260), "look_to": Vector3(300, 50, -500),
			"seconds": 7.5, "fov": 48.0, "fade": 1.2, "hour": 6.35, "text": "Klondike, im Winter 1897."},
		{"from": _over(region, 70, 590, 24), "to": _over(region, 112, 662, 11), "look_from": Vector3(170, 8, 760), "look_to": Vector3(185, 6, 770),
			"seconds": 7.5, "fov": 46.0, "hour": 6.7, "text": "Hunderttausend machen sich auf den Weg.\nDie meisten kommen nie an."},
		{"from": _stream(region, 0.30, 5.0), "to": _stream(region, 0.37, 3.2), "look_from": _stream(region, 0.42, 0.5), "look_to": _stream(region, 0.50, 0.5),
			"seconds": 7.0, "fov": 52.0, "hour": 7.1, "text": "Das Gold liegt unter Schnee und gefrorener Erde."},
		{"from": here + forward * 2.4 + side * 1.3 + Vector3.UP * 1.35, "to": here + forward * 3.1 + side * 0.5 + Vector3.UP * 1.45,
			"look_from": here + Vector3.UP * 1.5, "seconds": 6.0, "fov": 34.0, "hour": 7.6,
			"text": "%s ist angekommen.\nMit einer Pfanne, zwei Dollar und einem langen Winter vor sich." % player_name},
		{"from": here - forward * 5.0 + Vector3.UP * 2.2, "to": here - forward * 17.0 + Vector3.UP * 9.5, "look_from": here + forward * 6.0 + Vector3.UP * 1.4, "look_to": here + forward * 14.0 + Vector3.UP * 3.0,
			"seconds": 8.0, "fov": 55.0, "hour": 8.0, "title": "Klondike", "subtitle": "Gold, Schnee und ein weites Land"},
	]


## Fahrt über die Figur hinweg, wenn sie einen Ort zum ersten Mal erreicht.
static func arrival(region: CreekRegion, place: Dictionary) -> Array[Dictionary]:
	var here := region.player.global_position
	var target := Vector3(place["x"], 0, place["z"])
	target.y = region.terrain.top_at(target.x, target.z) + 2.0
	var way := Vector3(target.x - here.x, 0, target.z - here.z)
	if way.length() < 12.0:
		way = -region.camera_rig.global_basis.z
		way.y = 0.0
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	var goal := here + way * 40.0
	goal.y = maxf(region.terrain.top_at(goal.x, goal.z) + 2.0, here.y - 6.0)
	return [{"from": here - way * 4.5 + side * 1.2 + Vector3.UP * 1.9, "to": here - way * 13.0 + side * 6.0 + Vector3.UP * 8.5,
		"look_from": here + way * 12.0 + Vector3.UP * 1.6, "look_to": goal, "seconds": 6.5, "fov": 56.0, "fade": 0.0, "ease": true,
		"title": place["name"], "subtitle": WORDS.get(place["name"], "")}]


## Langsamer Bogen um einen Fundort mit einer Zeile aus dem Tagebuch.
static func find(region: CreekRegion, info: Dictionary, spot: Vector3, front := Vector3.ZERO) -> Array[Dictionary]:
	var here := region.player.global_position
	var back := Vector3(here.x - spot.x, 0, here.z - spot.z).normalized()
	# Häuser und Zelte zeigen ihre Vorderseite.
	if front.length() > 0.5:
		back = front
	if back.length() < 0.5:
		back = Vector3.BACK
	var wide: float = 7.0 + float(info.get("size", 0.0)) * 1.1
	if info["prop"] == "burnt_tree":
		wide = 14.0
	var look := spot + Vector3.UP * (2.8 if info["prop"] == "burnt_tree" else 0.25)
	# Die Richtung mit der freiesten Sicht gewinnt.
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var most := -1.0
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, 2.8] if front == Vector3.ZERO else [0.0, -0.8]:
		var a := spot + back.rotated(Vector3.UP, turn + 0.75) * wide + Vector3.UP * 1.6
		var b := spot + back.rotated(Vector3.UP, turn + 0.05) * wide * 0.72 + Vector3.UP * 2.0
		var room := 99.0
		for i in 5:
			var at := a.lerp(b, i / 4.0)
			var tree := region.vegetation.nearest_tree(Vector3(at.x, spot.y, at.z), 7.0)
			if tree.is_finite():
				room = minf(room, Vector2(tree.x - at.x, tree.z - at.z).length())
		if room > most + 0.5:
			most = room
			from = a
			to = b
	return [{"from": from, "to": to, "look_from": look, "seconds": clampf(info["text"].length() * 0.055, 6.0, 9.0), "fov": 46.0, "fade": 0.5, "title": info["title"], "text": info["text"]}]


## Augenblick: Figur im Vordergrund, dahinter Himmel, Sonne oder Schneetreiben.
static func moment(region: CreekRegion, id: String, info: Dictionary) -> Array[Dictionary]:
	var here := region.player.global_position
	var way := -region.camera_rig.global_basis.z
	if id in ["dawn", "dusk"]:
		way = region.daylight.light.global_basis.z
	way = Vector3(way.x, 0, way.z).normalized()
	var side := way.cross(Vector3.UP)
	var shot := {"seconds": 9.0, "fade": 0.6, "title": info["title"], "text": info["text"]}
	match id:
		"aurora":
			shot.merge({"from": here - way * 4.6 + side * 1.4 + Vector3.UP * 1.0, "to": here - way * 5.4 + side * 0.6 + Vector3.UP * 0.8,
				"look_from": here + way * 14.0 + Vector3.UP * 4.0, "look_to": here + way * 14.0 + Vector3.UP * 11.0, "fov": 68.0, "ease": true})
		"dawn", "dusk":
			shot.merge({"from": here - way * 3.4 + side * 1.9 + Vector3.UP * 1.3, "to": here - way * 5.6 + side * 2.4 + Vector3.UP * 1.9,
				"look_from": here + way * 30.0 + Vector3.UP * 4.0})
		_:
			shot.merge({"from": here + way * 5.4 + side * 1.6 + Vector3.UP * 1.3, "to": here + way * 4.2 + side * 0.9 + Vector3.UP * 1.4,
				"look_from": here + side * 0.9 + Vector3.UP * 1.55, "fov": 46.0})
	shot.merge({"fov": 55.0})
	return [shot]


## Punkt über dem Goldbach. `share` = Anteil der Strecke von der Quelle an.
static func _stream(region: CreekRegion, share: float, height: float) -> Vector3:
	var points: Array = region.data.waters[0]["points"]
	var point: Array = points[int(points.size() * share)]
	return _over(region, point[0], point[1], height)


static func _over(region: CreekRegion, x: float, z: float, height: float) -> Vector3:
	return Vector3(x, region.terrain.top_at(x, z) + height, z)
