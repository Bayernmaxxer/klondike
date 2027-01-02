extends GutTest
## Gemeinsamer Aufbau für die Tests in anderen Regionen, hier am Chilkoot-Pass.

var game: Game


func prepare(state: GameState) -> void:
	state.move_to("chilkoot")


func before_all() -> void:
	SaveManager.folder = "user://test_" + get_script().resource_path.get_file().get_basename()
	SaveManager.start_new(1)
	prepare(SaveManager.state)
	game = load("res://ui/game.tscn").instantiate()
	add_child(game)
	if not game.region or not game.region.is_built:
		await wait_until(func() -> bool: return game.region != null and game.region.is_built, 60.0)
	game.wildlife.spawning = false
	game.encounters.enabled = false
	game.region.player.controls = null


func after_all() -> void:
	game.free()
	SaveManager.delete(1)
	SaveManager.folder = SaveManager.FOLDER
	SaveManager.state = null


func _walk(x: float, z: float, seconds: float) -> bool:
	var player := game.region.player
	for i in int(seconds * 60.0):
		var way := Vector3(x - player.global_position.x, 0, z - player.global_position.z)
		if way.length() < 0.6:
			player.scripted_move = Vector3.ZERO
			return true
		player.scripted_move = way.normalized()
		await wait_physics_frames(1)
	player.scripted_move = Vector3.ZERO
	return false
