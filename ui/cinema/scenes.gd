class_name Scenes
extends RefCounted
## Drehbuch: Vorspann und Kamerafahrten zu neuen Orten.

const WORDS := {
	"Goldbach": "Kaltes Wasser, schwarzer Sand",
	"Dawson City": "Eine Stadt aus Zelten, Brettern und Hoffnung",
	"Eldorado-Mündung": "Wo zwei Bäche ihr Gold zusammentragen",
	"Oberer Eldorado": "Weiter oben wird das Tal still",
	"Westschlucht": "Hier hallt jeder Schritt",
	"Aussichtsgipfel": "Das ganze Land liegt dir zu Füßen",
	"Hochwiese": "Offener Himmel, frische Fährten",
	"Quelle des Goldbachs": "Hier fängt alles an",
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


## Punkt über dem Goldbach. `share` = Anteil der Strecke von der Quelle an.
static func _stream(region: CreekRegion, share: float, height: float) -> Vector3:
	var points: Array = region.data.waters[0]["points"]
	var point: Array = points[int(points.size() * share)]
	return _over(region, point[0], point[1], height)


static func _over(region: CreekRegion, x: float, z: float, height: float) -> Vector3:
	return Vector3(x, region.terrain.top_at(x, z) + height, z)
