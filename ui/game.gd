class_name Game
extends Node
## Spielablauf: Ladebild, Region, Bedienung, Fenster, Speichern und Messwerte.

const START_SCREEN := "res://ui/start_screen.tscn"
const SAMPLE_SECONDS := 5.0
const AUTOSAVE_SECONDS := 60.0
const ROOM_CENTS := 200
const LOADING_TEXTS: Array[String] = [
	"„Wer dem Wasser folgt, findet Leute.“\nConstable Pike",
	"„Gold wird nicht schlecht. Menschen schon.“\nAugust Weber",
	"„Jeder Berg sieht aus, als läge dahinter noch einer.“\naus deinem Tagebuch",
	"„Im Winter hörst du deine Schritte. Und die der anderen.“\naus deinem Tagebuch",
]
## Mitte von Tr'ochëk an der Flussmündung.
const TROCHEK := Vector2(-109.0, 834.0)
const KEYS: Array[String] = ["use", "use_second", "use_third"]

@onready var _loading: Control = %Loading
@onready var _bar: ProgressBar = %Bar
@onready var _stats: Label = %Stats
@onready var _menu: Control = %Menu
@onready var _hint: Label = %Hint
@onready var _choice: OptionButton = %QualityChoice

var region: CreekRegion
var controls := ControlInput.new()
var state: GameState
var gold_work := GoldWork.new()
var hud := PlayHud.new()
var camp := Camp.new()
var life := WorldLife.new()
var sounds := Sounds.new()
var quests: QuestLog
var quest_world := QuestWorld.new()
var talk: Talk
var horse := Horse.new()
var wildlife := Wildlife.new()
var hunting := Hunting.new()
var cave := Cave.new()
var claims := ClaimsWorld.new()
var finds := FindsWorld.new()
var encounters := Encounters.new()
var troops := Troops.new()
var battles := Battles.new()
var river := RiverWorld.new()
var pass_world := PassWorld.new()
var north := NorthWorld.new()
var sled := DogSled.new()
var interiors := Interiors.new()
var cinema := Cinema.new()
var business := BusinessWorld.new()
var score := Score.new()
## Vorspann und Ankunftsfahrten. Das Startbild schaltet sie ein, Tests laufen ohne.
static var shows_films := false
static var is_fresh := false

var _home_hours := 0.0
var _sample_time := -4.0
var _sample_frames := 0
var _was_captured := false
var _place_fade: Tween
var _tour: JavaScriptObject
var _journey: JavaScriptObject
var _window: GameWindow
var _options: Array[Dictionary] = []
var _since_save := 0.0
var _resting := false
var _look_around := 0.0
var _count := 3.0
var _ride_from := Vector3.INF
var _talking: Node3D
## Kameraort beim Gespräch, relativ zum Gesicht.
var _talk_eye := Vector3.INF
## Schwaches Licht von der Kamera, damit Gesichter im Schatten lesbar bleiben.
var _talk_light := OmniLight3D.new()
var _conversation: TalkWindow


func _ready() -> void:
	%Hud.add_child(controls)
	%Hud.move_child(controls, 0)
	%Hud.add_child(hud)
	%Hud.move_child(hud, 1)
	hud.hide()
	if SaveManager.state == null:
		SaveManager.start_new(Settings.last_slot)
	state = SaveManager.state
	add_child(score)
	add_child(cinema)
	%LoadingText.text = LOADING_TEXTS.pick_random()
	_setup_menu()
	controls.hide()
	region = preload("res://world/regions/creek/creek_region.tscn").instantiate()
	region.id = state.region
	region.failed.connect(_show_load_error)
	region.progress_changed.connect(func(value: float) -> void: _bar.value = value)
	region.built.connect(_start)
	region.place_entered.connect(_show_place)
	add_child(region)


func _show_load_error() -> void:
	%LoadingText.text = "Diese Gegend konnte nicht geladen werden. Prüfe deine Internetverbindung."
	_bar.hide()
	var back := Button.new()
	back.text = "Zurück zum Startbild"
	back.position = Vector2(40, 40)
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(START_SCREEN))
	_loading.add_child(back)


func _start() -> void:
	region.use_controls(controls)
	for place: Dictionary in region.data.places:
		%TravelChoice.add_item(place["name"])
	%TravelChoice.select(-1)
	_offer_tour()
	_start_work()
	controls.show()
	hud.show()
	_loading.hide()
	%MenuButton.show()
	_hint.text = (
		"Links ziehen: laufen, ganz nach außen: rennen\nRechts wischen: umsehen" if DisplayServer.is_touchscreen_available()
		else "Klicken, um dich umzusehen\nWASD: laufen, Umschalt: rennen, E: benutzen\nTab: Rucksack, M: Karte, J: Tagebuch, C: Kinokamera, Esc: Menü")
	_start_films()
	print("KLONDIKE_WORLD_READY")


func _start_films() -> void:
	cinema.setup(region)
	cinema.started.connect(func() -> void:
		hud.hide()
		_hint.hide()
		_options.clear()
		%MenuButton.hide()
		_stats.modulate.a = 0.0
		%Place.modulate.a = 0.0)
	cinema.ended.connect(func() -> void:
		hud.show()
		%MenuButton.show()
		_stats.modulate.a = 1.0)
	hunting.hurt.connect(cinema.stop_following)
	if shows_films and is_fresh:
		state.explored.visit(0)
	state.explored.place_found.connect(_arrive)
	if shows_films and is_fresh:
		is_fresh = false
		score.play("title")
		_play_film(Scenes.intro(region, state.player_name), _show_hint)
	else:
		_show_hint()


func _show_hint() -> void:
	_hint.show()
	get_tree().create_timer(9.0).timeout.connect(_hint.hide)


## Kamerafahrt: Die Figur bleibt stehen und die Zeit hält an.
func _play_film(shots: Array[Dictionary], done := Callable()) -> void:
	var player := region.player
	player.controls = null
	player.scripted_move = Vector3.ZERO
	for shot: Dictionary in shots:
		shot["start"] = func() -> void:
			life.film_clear = shot.has("hour")
			life.film_hour = shot.get("hour", state.clock.hour())
	cinema.play(shots, func() -> void:
		life.film_hour = -1.0
		player.controls = controls
		controls.release_all()
		if done.is_valid():
			done.call())


## Auch an der Mündung bleibt Holzschlagen nicht ohne Folgen. Höchstens einmal am Tag.
func _mind_the_trees() -> void:
	var here := region.player.global_position
	if not region.is_home() or Vector2(here.x, here.z).distance_to(TROCHEK) > 120.0 or state.flags.get("trochek_wood", "") == str(state.clock.day()):
		return
	state.flags["trochek_wood"] = str(state.clock.day())
	state.fame["trondek"] = state.fame.get("trondek", 0) - 1
	hud.say("Daniel sieht dir von Tr'ochëk aus zu. Hier stehen kaum noch Bäume.")


## Erste Fahrt mit dem Kanu: kurze Einblendung, danach nie wieder.
func _cast_off() -> void:
	if state.flags.has("afloat"):
		return
	state.flags["afloat"] = "yes"
	score.play("vista")
	cinema.announce("Yukon River", "Der Weg, der alle hergebracht hat", 5.5)


## Ein Ort wurde zum ersten Mal erreicht.
func _arrive(index: int) -> void:
	if cinema.is_playing:
		# Erst den laufenden Film zu Ende sehen.
		cinema.ended.connect(func() -> void: _arrive(index), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	var place: Dictionary = region.data.places[index]
	if _place_fade:
		_place_fade.kill()
	%Place.modulate.a = 0.0
	score.play("vista")
	if shows_films and _is_calm():
		_play_film(Scenes.arrival(region, place))
	else:
		cinema.announce(place["name"], Scenes.WORDS.get(place["name"], ""), 5.5)


## Ruhig genug für eine Kamerafahrt?
func _is_calm() -> bool:
	return wildlife.hunters() == 0 and not battles.is_active() and not (_is_working() or horse.is_ridden or sled.is_ridden or river.canoe.is_boarded or region.player.is_sliding or cinema.is_following or cinema.is_playing or cinema.is_announcing() or hunting.is_aiming)


## Erstes Polarlicht, erster Sturm und so weiter, nur wenn die Kamera freie Sicht hat.
func _notice_moment() -> void:
	var id := Moments.current(state, life.weather_now())
	if id.is_empty() or not _is_calm() or not region.player.is_on_floor():
		return
	var shots := Scenes.moment(region, id, Moments.data()[id])
	var head := region.player.global_position + Vector3.UP * 1.6
	if not (cinema.sees(shots[0]["from"], head) and cinema.sees(shots[0]["to"], head)) or region.vegetation.nearest_tree(head, 5.0).is_finite():
		return
	state.flags["moment_" + id] = "seen"
	score.play("vista")
	if shows_films:
		_play_film(shots)
	else:
		cinema.announce(Moments.data()[id]["title"], "", 5.5)
		hud.say(Moments.data()[id]["text"])


## Ein besonderer Ort in der Wildnis: Die Kamera umkreist ihn, dazu eine Zeile aus dem Tagebuch.
func _discover(id: String, spot: Vector3) -> void:
	var info: Dictionary = FindsWorld.data()[id]
	score.play("vista")
	if shows_films and _is_calm():
		_play_film(Scenes.find(region, info, spot, finds.front(id)))
	else:
		cinema.announce(info["title"], "", 5.5)
		hud.say(info["text"])


func _start_work() -> void:
	region.add_child(gold_work)
	gold_work.setup(region, state)
	gold_work.message.connect(hud.say)
	gold_work.pan_started.connect(hud.show_pan)
	gold_work.pan_ended.connect(hud.show_pan.bind(null))
	gold_work.progress_worth_saving.connect(save)
	gold_work.gold_found.connect(func(grams: float) -> void: sounds.play("gold", clampf(0.35 + grams * 0.1, 0.35, 0.9), 0.0))
	gold_work.shoveled.connect(sounds.play.bind("dig", 0.7))
	add_child(sounds)
	region.add_child(camp)
	camp.setup(region, state)
	camp.message.connect(hud.say)
	camp.chopped.connect(sounds.play.bind("chop", 0.7))
	camp.chopped.connect(_mind_the_trees)
	camp.progress_worth_saving.connect(save)
	camp.cook_requested.connect(_open_meal)
	camp.sleep_requested.connect(_sleep)
	region.add_child(life)
	life.setup(region, state, camp, sounds)
	life.message.connect(hud.say)
	life.passed_out.connect(_pass_out)
	life.storm_began.connect(func() -> void:
		if region.indoors:
			hud.say("Draußen bricht ein Schneesturm los. Gut, dass du hier drin bist.")
		elif not (region.underground or cinema.is_playing or cinema.is_announcing()):
			cinema.announce("Schneesturm", "Geh in ein Haus oder grab dir ein Schneeloch", 5.0))
	life.storm_ended.connect(func() -> void: hud.say("Der Sturm ist vorbei. Alles liegt still unter frischem Schnee."))
	state.business.message.connect(hud.say)
	region.player.stepped.connect(_step_sound)
	_start_town()
	if region.post:
		region.post.interactable.options = func() -> Array[Dictionary]:
			return [{"text": "Mit Ole sprechen", "call": _start_talk.bind("ole", "Ole", region.post.trader, true)},
				{"text": "Handeln", "call": _open_shop.bind("trading_post")}]
	state.changed.connect(func() -> void: hud.show_purse(state))
	state.backpack.changed.connect(_dress_player)
	_dress_player()
	hud.show_purse(state)
	if state.position.size() == 3:
		region.travel_to_point(state.position[0], state.position[1])
		region.camera_rig.yaw = state.position[2]
	elif region.is_home() and state.stats["pans"] == 0:
		hud.say("Geh an den Bach und wasche deine erste Pfanne Gold.")


func _start_town() -> void:
	quests = QuestLog.new(state)
	talk = Talk.new(state, quests, life.weather)
	talk.shop_requested = _open_shop
	talk.ride_requested = _ride_to_creek
	talk.journey_requested = _travel
	talk.horse_bought = horse.buy
	talk.canoe_taken = river.canoe.take
	talk.sled_bought = sled.buy
	region.player.slide_ended.connect(_slid_to_a_stop)
	finds.granted.connect(func(what: String, spot: Vector3, turn: float) -> void:
		if what == "sled":
			sled.claim(spot, turn)
			sounds.play("bark", 0.9, 0.16)
		else:
			river.canoe.claim(spot)
			sounds.play("splash", 0.4))
	talk.wood_requested = _saw_wood
	talk.luxury_requested = _open_luxury
	talk.duty_requested = _serve
	talk.hint_source = func() -> String: return finds.hint(region.player.global_position)
	for place: Town in region.towns():
		place.populate(state)
	region.add_child(horse)
	if region.is_home():
		horse.setup(region, state)
	horse.message.connect(hud.say)
	region.add_child(sled)
	sled.setup(region, state)
	sled.message.connect(hud.say)
	sled.barked.connect(func(power: float) -> void: sounds.play("bark", power, 0.16))
	sled.journey_requested.connect(_plan_journey)
	sled.progress_worth_saving.connect(save)
	region.player.stepped_on_hoof.connect(func(foot: Vector3, speed: float) -> void: _step_sound("", foot, Vector3.ZERO, speed + 1.5))
	for place: Town in region.towns():
		place.talk_requested.connect(func(resident: Resident) -> void:
			resident.partner = region.player
			_start_talk(resident.id, resident.info["name"], resident, resident.spot_name == "work"))
		place.service_requested.connect(func(_building: String) -> void: _sleep_in_hotel())
		place.hammered.connect(func(at: Vector3) -> void:
			var distance := at.distance_to(region.player.global_position)
			sounds.play("hammer", 0.35 * (1.0 - smoothstep(2.0, 30.0, distance)), 0.04))
	region.add_child(quest_world)
	quest_world.setup(region, state, quests)
	quest_world.message.connect(hud.say)
	quests.changed.connect(save)
	_start_wild()


func _start_wild() -> void:
	region.add_child(wildlife)
	wildlife.setup(region, state, camp)
	wildlife.message.connect(hud.say)
	wildlife.howled.connect(sounds.play.bind("wolf", 0.55, 0.05))
	region.add_child(hunting)
	hunting.setup(region, state, wildlife)
	hunting.is_free = func() -> bool:
		return not (_menu.visible or _window or _conversation or _is_working() or region.indoors or horse.is_ridden or sled.is_ridden or river.canoe.is_boarded or pass_world.is_loaded() or region.player.is_sliding)
	hunting.message.connect(hud.say)
	hunting.shot.connect(sounds.play.bind("shot", 0.9, 0.03))
	hunting.shot.connect(func() -> void:
		if region.is_home() and Law.shot_fired(state, region.player.global_position):
			hud.say("In der Stadt wird nicht geschossen! Constable Pike schreibt %s Buße auf." % Market.money(Law.SHOT_FINE)))
	hunting.reloaded.connect(sounds.play.bind("reload", 0.5))
	hunting.struck.connect(sounds.play.bind("chop", 0.4))
	hunting.hurt.connect(hud.flash_wound)
	wildlife.bitten.connect(func(_power: float) -> void: sounds.play("growl", 0.8))
	hunting.progress_worth_saving.connect(save)
	region.add_child(cave)
	if region.is_home():
		cave.setup(region, state, quests)
	cave.fade = hud.fade_through
	cave.message.connect(hud.say)
	cave.picked.connect(sounds.play.bind("hammer", 0.6))
	cave.dripped.connect(func() -> void: sounds.play("drip", randf_range(0.08, 0.3), 0.2))
	cave.gold_struck.connect(func(_grams: float) -> void: sounds.play("gold", 0.8))
	cave.progress_worth_saving.connect(save)
	region.add_child(finds)
	finds.setup(region, state)
	finds.message.connect(hud.say)
	cinema.started.connect(func() -> void: finds.is_waiting = true)
	cinema.ended.connect(func() -> void: finds.is_waiting = false)
	finds.discovered.connect(_discover)
	finds.rest_requested.connect(_sleep.bind(true))
	finds.picked.connect(sounds.play.bind("dig", 0.5))
	finds.boomed.connect(sounds.play.bind("shot", 1.0))
	finds.tuned.connect(score.play.bind("title"))
	finds.gold_found.connect(func(_grams: float) -> void: sounds.play("gold", 0.9))
	finds.progress_worth_saving.connect(save)
	finds.ravens.called.connect(func(distance: float) -> void: sounds.play("raven", 0.5 * (1.0 - smoothstep(30.0, 420.0, distance)), 0.12))
	region.add_child(troops)
	troops.setup(region, state)
	region.add_child(battles)
	battles.setup(region, state, quests)
	battles.is_free = func() -> bool:
		return not (_menu.visible or _window or _conversation or _is_working() or cinema.is_playing or encounters.stranger)
	battles.message.connect(hud.say)
	battles.shot.connect(func(distance: float) -> void:
		sounds.play("shot", lerpf(0.75, 0.10, smoothstep(5.0, 220.0, distance)), 0.12))
	battles.wounded.connect(hunting.wound)
	battles.looted.connect(sounds.play.bind("coins", 0.7))
	battles.progress_worth_saving.connect(save)
	hunting.battles = battles
	region.add_child(river)
	if region.is_home():
		river.setup(region, state)
	elif region.id == "north":
		river.setup_ice(region, state)
	river.message.connect(hud.say)
	river.bell_rung.connect(sounds.play.bind("bell", 0.8, 0.0))
	river.canoe.message.connect(hud.say)
	river.canoe.boarded.connect(_cast_off)
	river.canoe.stroked.connect(func() -> void: sounds.play("splash", randf_range(0.10, 0.18), 0.15))
	river.canoe.progress_worth_saving.connect(save)
	river.fishing.message.connect(hud.say)
	river.fishing.started.connect(hud.show_fish)
	river.fishing.ended.connect(hud.show_fish.bind(null))
	river.fishing.bitten.connect(sounds.play.bind("splash", 0.5))
	river.fishing.landed.connect(sounds.play.bind("splash", 0.7))
	river.fishing.progress_worth_saving.connect(save)
	region.add_child(encounters)
	encounters.setup(region, state)
	encounters.is_free = func() -> bool:
		return _is_calm() and not (_menu.visible or _window or _conversation or _resting)
	encounters.talk_requested.connect(func(stranger: Stranger) -> void:
		_start_talk(stranger.id, stranger.info.get("called", stranger.info["name"]), stranger, true))
	region.add_child(pass_world)
	if region.id == "chilkoot":
		pass_world.setup(region, state, quests)
		pass_world.message.connect(hud.say)
		pass_world.paid.connect(sounds.play.bind("coins", 0.6))
		pass_world.progress_worth_saving.connect(save)
	region.add_child(north)
	if region.id == "north":
		north.setup(region, state, quests)
		river.fishing.holes = north.holes
		north.message.connect(hud.say)
		north.barked.connect(func(power: float) -> void: sounds.play("bark", power, 0.16))
	region.add_child(interiors)
	interiors.setup(region, state, finds)
	interiors.strike = cave.strike
	interiors.picked.connect(sounds.play.bind("dig", 0.5))
	interiors.gold_struck.connect(func(_grams: float) -> void: sounds.play("gold", 0.8))
	interiors.fade = hud.fade_through
	interiors.message.connect(hud.say)
	interiors.sleep_requested.connect(_sleep.bind(true))
	interiors.room_requested.connect(_sleep_in_hotel)
	interiors.meal_requested.connect(_open_meal)
	interiors.bought.connect(sounds.play.bind("coins", 0.8))
	interiors.progress_worth_saving.connect(save)
	interiors.talk_requested.connect(func(resident: Resident, model: PlayerModel) -> void:
		_start_talk(resident.id, resident.info["name"], model, resident.spot_name == "work"))
	interiors.books_requested.connect(_open_books)
	interiors.help_requested.connect(_help_out)
	interiors.luxury_used.connect(_enjoy)
	region.add_child(business)
	if region.is_home():
		business.setup(region, state, interiors)
	business.message.connect(hud.say)
	business.bought.connect(sounds.play.bind("coins", 0.9))
	business.books_requested.connect(_open_books)
	business.progress_worth_saving.connect(save)
	business.burst.connect(func(distance: float) -> void: sounds.play("shot", 0.45 * (1.0 - smoothstep(60.0, 500.0, distance)), 0.3))
	interiors.chest_requested.connect(func(house: String) -> void:
		var window := StashWindow.new(state, house)
		window.moved.connect(save)
		open_window(window))
	region.add_child(claims)
	if region.is_home():
		claims.setup(region, state)
	claims.message.connect(hud.say)
	claims.shoveled.connect(sounds.play.bind("dig", 0.7))
	claims.gold_found.connect(func(_grams: float) -> void: sounds.play("gold", 0.8))
	claims.progress_worth_saving.connect(save)
	claims.office_requested.connect(func(claim: Claim) -> void:
		var window := ClaimWindow.new(state, claim)
		window.edited.connect(save)
		open_window(window))


## Die Figur ist mit etwas beschäftigt, das nicht unterbrochen werden soll.
func _is_working() -> bool:
	return _resting or gold_work.is_busy() or camp.is_busy() or hunting.is_busy() or cave.is_busy() or claims.is_busy() or river.is_busy()


func _dress_player() -> void:
	region.player.model.wear(state.outfit())


## Gespräch: Die Welt läuft weiter, aber die Figur bleibt stehen und die Kamera zeigt das Gegenüber.
func _start_talk(id: String, speaker: String, who: Node3D, at_work: bool) -> void:
	cinema.stop_following()
	talk.begin(id, at_work)
	_talking = who
	_talk_eye = Vector3.INF
	var player := region.player
	var way := who.global_position - player.global_position
	player.work_facing = atan2(way.x, way.z)
	region.camera_rig.close_up = _talk_camera
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_captured = false
	controls.release_all()
	hud.hide()
	_hint.hide()
	%Place.modulate.a = 0.0
	if _place_fade:
		_place_fade.kill()
	_talk_light.omni_range = 3.0
	_talk_light.light_energy = 0.55
	_talk_light.light_specular = 0.0
	_talk_light.light_color = Color(1.0, 0.93, 0.85)
	if _talk_light.get_parent() == null:
		region.camera_rig.camera.add_child(_talk_light)
	_talk_light.show()
	_conversation = TalkWindow.new(load("res://data/dialogs/%s.dialogue" % id), talk, speaker)
	%Hud.add_child(_conversation)
	_conversation.closed.connect(_end_talk)


func _end_talk() -> void:
	_conversation = null
	_talk_light.hide()
	if _talking is Resident or _talking is Stranger:
		_talking.set("partner", null)
	_talking = null
	region.player.work_facing = NAN
	region.camera_rig.close_up = Callable()
	hud.show()
	save()
	if not controls.touch_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if talk.afterwards.is_valid():
		talk.afterwards.call()


## Schräg von vorn auf das Gesicht des Gegenübers, möglichst ohne Pfosten im Bild.
func _talk_camera() -> Transform3D:
	var model: PlayerModel = _talking if _talking is PlayerModel else _talking.get_child(0)
	var face := model.bone_transform("Head").origin + Vector3.UP * 0.07
	if _talk_eye.is_finite():
		return Transform3D(Basis.IDENTITY, face + _talk_eye).looking_at(face + Vector3.DOWN * 0.3)
	var here := region.player.global_position
	var back := Vector3(here.x - face.x, 0, here.z - face.z).normalized()
	var space := region.get_world_3d().direct_space_state
	_talk_eye = back * 1.0 + Vector3.UP * 0.05
	for turn: float in [0.55, -0.55, 0.85, -0.85, 0.3, -0.3]:
		var offset := back.rotated(Vector3.UP, turn) * 1.12 + Vector3.UP * 0.05
		var side := offset.cross(Vector3.UP).normalized() * 0.22
		var free := true
		for shift: Vector3 in [side, -side, Vector3.ZERO]:
			var ray := PhysicsRayQueryParameters3D.create(face + offset * 0.4 + shift, face + offset * 1.1 + shift)
			free = free and space.intersect_ray(ray).is_empty()
		if free:
			_talk_eye = offset
			break
	return Transform3D(Basis.IDENTITY, face + _talk_eye).looking_at(face + Vector3.DOWN * 0.3)


func _sleep_in_hotel() -> void:
	if _resting or state.cents < ROOM_CENTS:
		return
	state.cents -= ROOM_CENTS
	state.changed.emit()
	_sleep(true)


## Buße abarbeiten: ein paar Stunden an der Säge hinter der Wache.
func _saw_wood() -> void:
	if _resting or state.fine <= 0:
		return
	_resting = true
	sounds.play("chop", 0.7)
	hud.fade_through(func() -> void:
		var hours := Law.work_hours(state)
		life.sleep_through(hours, true)
		state.vitals.food = maxf(10.0, state.vitals.food - hours * 1.5)
		state.fine = 0
		_resting = false
		save()
		hud.say("Nach %d Stunden an der Säge bist du mit der Polizei quitt." % ceili(hours)))


## Eine Schicht im Fort oder bei der Kavallerie. Die Zeit vergeht im Dunkeln.
func _serve(duty: String) -> void:
	if _resting or not Duty.is_open(state, duty):
		return
	_resting = true
	var info: Dictionary = Duty.data()[duty]
	sounds.play(info["sound"], 0.7)
	hud.fade_through(func() -> void:
		var before := Duty.rank(state, info["post"])
		var day := state.clock.day()
		life.sleep_through(info["hours"], true)
		# Zum Dienst gehören ein Ofen und ein Teller Eintopf.
		state.vitals.warmth = maxf(state.vitals.warmth, 60.0)
		var cents := Duty.finish(state, duty, day)
		_resting = false
		save()
		sounds.play("coins", 0.6)
		var words := "%s\n+ %s" % [info["text"], Market.money(cents)]
		if Duty.rank(state, info["post"]) != before:
			words += "\nBefördert! Du bist jetzt %s." % Duty.rank(state, info["post"])
		hud.say(words))


func _open_books(id: String) -> void:
	var window := BusinessWindow.new(state, id)
	window.edited.connect(save)
	window.paid.connect(sounds.play.bind("coins", 0.7))
	open_window(window)


func _open_luxury() -> void:
	var window := LuxuryWindow.new(state)
	window.bought.connect(func(id: String) -> void:
		sounds.play("coins", 0.9)
		if id == "fireworks":
			business.light_fireworks()
			hud.say("Die Zünder sind bereit. Geh vor die Tür und schau nach oben!")
		business.refresh()
		save())
	open_window(window)


## Vier Stunden im eigenen Geschäft: Man schafft so viel wie zwei Angestellte.
func _help_out(id: String) -> void:
	if _resting:
		return
	_resting = true
	sounds.play("hammer", 0.4)
	hud.fade_through(func() -> void:
		var shop := state.business.at(id)
		state.business.advance(state.clock.hours, state, life.weather)
		var before: int = shop.stats["earned"]
		state.business.helping = id
		life.sleep_through(4.0, true)
		state.business.advance(state.clock.hours, state, life.weather)
		state.business.helping = ""
		state.vitals.warmth = maxf(state.vitals.warmth, 65.0)
		state.vitals.food = maxf(10.0, state.vitals.food - 6.0)
		_resting = false
		save()
		sounds.play("coins", 0.7)
		hud.say("Vier Stunden hinter dem Tresen: %s mehr in der Kasse." % Market.money(shop.stats["earned"] - before)))


## Kleine Freuden in der eigenen Villa.
func _enjoy(id: String) -> void:
	match id:
		"grand_piano":
			score.play("title")
			hud.say("Du spielst. Der Flügel kann es besser als du, aber er sagt nichts.")
		"gramophone":
			score.play("vista")
			hud.say("Es knistert, dann singt jemand in Mailand nur für dich.")
		"bath":
			state.vitals.warmth = 100.0
			state.vitals.wet = 0.0
			sounds.play("splash", 0.4)
			hud.say("Heißes Wasser bis zum Kinn. Draußen darf es jetzt ruhig stürmen.")
		"billiard":
			sounds.play("hammer", 0.3, 0.4)
			hud.say(["Drei Kugeln versenkt, eine davon absichtlich.", "Du gewinnst gegen dich selbst. Knapp.", "Die weiße Kugel liegt jetzt unter dem Sofa."].pick_random())
		"bear_rug":
			hud.say("Weich. Der Bär hat seine Meinung nicht geändert.")
		"portrait":
			hud.say("%s, in Öl. Der Blick sagt: Ich hatte einmal zwei Dollar." % state.player_name)


func _sled_down() -> void:
	_ride_from = region.player.global_position
	region.player.start_toboggan()


## Wie weit ging die Abfahrt? Rekorde werden gemerkt.
func _slid_to_a_stop() -> void:
	if not _ride_from.is_finite():
		return
	var here := region.player.global_position
	var far := Vector2(here.x - _ride_from.x, here.z - _ride_from.z).length()
	var fall := _ride_from.y - here.y
	_ride_from = Vector3.INF
	if far < 15.0:
		return
	var record: bool = far > float(state.stats.get("sled_record", 0.0)) + 1.0
	if record:
		state.stats["sled_record"] = snappedf(far, 0.1)
	hud.say("%d Meter weit und %d Meter tiefer.%s" % [roundi(far), maxi(0, roundi(fall)), " Dein neuer Rekord!" if record else ""])


## Schneeloch graben und warten, bis der Sturm vorbei ist.
func _dig_in() -> void:
	var left := life.storm_left()
	if _resting or left <= 0.0:
		return
	_resting = true
	cinema.stop_following()
	sounds.play("dig", 0.8)
	hud.fade_through(func() -> void:
		wildlife.clear()
		life.sleep_through(left + 0.2, false, true)
		_resting = false
		save()
		hud.say("%d Stunden unter dem Schnee, eng, dunkel und windstill. Dann wird es oben ruhig." % maxi(1, roundi(left))))


func _ride_to_creek() -> void:
	if _resting:
		return
	_resting = true
	hud.fade_through(func() -> void:
		life.sleep_through(1.0)
		horse.dismount()
		sled.leave()
		river.canoe.drop()
		interiors.leave()
		region.travel_to(0)
		_resting = false
		save()
		hud.say("Samuel setzt dich am Goldbach ab."))


## Eigenes Gespann: Ziel aussuchen.
func _plan_journey() -> void:
	if pass_world.is_loaded():
		hud.say("Erst die Last abliefern, dann reisen.")
		return
	if life.storm_left() > 0.0:
		hud.say("Die Hunde rollen sich ein und rühren sich nicht. Bei diesem Sturm fährt niemand.")
		return
	var window := JourneyWindow.new(state)
	window.chosen.connect(_travel)
	open_window(window)


## Mit dem Hundeschlitten in eine andere Region. Erst laden, dann zahlen, dann losfahren.
func _travel(to: String, cents: int) -> void:
	if _resting or state.cents < cents:
		return
	_resting = true
	if not RegionStore.is_ready(to):
		hud.say("Der Schlitten wird beladen …")
		if not await RegionStore.fetch(to, self, func(share: float) -> void: hud.say("Der Schlitten wird beladen … %d %%" % roundi(share * 100.0))):
			_resting = false
			hud.say("Die Gegend konnte nicht geladen werden. Prüfe deine Internetverbindung und versuch es noch einmal.")
			return
	hud.fade_through(func() -> void:
		depart(to, cents)
		get_tree().change_scene_to_file("res://ui/game.tscn"))


## Alles, was eine Reise am Spielstand ändert.
func depart(to: String, cents: int) -> void:
	interiors.leave()
	horse.dismount()
	sled.leave()
	river.canoe.drop()
	pass_world.drop_load()
	save()
	state.cents -= cents
	var before := state.clock.hours
	var hours := JourneyWindow.hours(state.region, to)
	state.clock.hours += hours
	state.claims.advance(before, state.clock.hours, state)
	for sluice in state.sluices:
		sluice.update(hours * GameClock.SECONDS_PER_HOUR)
	if not state.sled.is_empty():
		state.sled["energy"] = 100.0
	# Unterwegs gab es Decken, Bohnen und ein Feuer am Abend.
	state.vitals.load_state({"warmth": maxf(75.0, state.vitals.warmth), "food": maxf(65.0, state.vitals.food), "health": maxf(70.0, state.vitals.health), "wet": 0.0})
	state.move_to(to)
	SaveManager.save()


func save() -> void:
	if not region.is_built:
		return
	var here := region.player.global_position
	if region.underground:
		here = interiors.outside() if region.indoors else cave.outside()
	if horse.is_ridden:
		state.horse = {"x": snappedf(here.x, 0.01), "z": snappedf(here.z, 0.01), "turn": snappedf(region.player.heading, 0.01)}
	river.canoe.note()
	sled.note()
	state.position = [snappedf(here.x, 0.01), snappedf(here.z, 0.01), snappedf(region.camera_rig.yaw, 0.01)]
	_since_save = 0.0
	if not SaveManager.save():
		hud.say("Speichern nicht möglich. Vielleicht ist der private Modus an.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and region and region.is_built:
		save()


func open_window(window: GameWindow) -> void:
	cinema.stop_following()
	_pause()
	_window = window
	%Hud.add_child(window)
	window.closed.connect(func() -> void:
		_window = null
		_resume())


func _open_shop(prices: String) -> void:
	var title: String = {"dawson_store": "Kaufhaus Caldwell", "sheep_camp": "Harkers Zelt", "pauline": "Duartes Lager"}.get(prices, "Handelsposten")
	var market := Market.load_from("res://data/prices/%s.json" % prices)
	market.demand = state.demand
	market.place = prices
	market.favor = Law.price_factor(state.fame.get("traders", 0))
	var shop := ShopWindow.new(state, market, title)
	shop.traded.connect(save)
	shop.traded.connect(sounds.play.bind("coins", 0.6))
	open_window(shop)


func _open_backpack() -> void:
	var window := BackpackWindow.new(state)
	window.place_requested.connect(func(kind: String) -> void:
		if region.underground:
			hud.say("Nicht hier drinnen." if region.indoors else "Nicht hier unten. Der Rauch zieht nicht ab.")
		else:
			camp.place(kind))
	window.eaten.connect(sounds.play.bind("eat", 0.6))
	open_window(window)


func _open_meal() -> void:
	var window := MealWindow.new(state)
	window.eaten.connect(sounds.play.bind("eat", 0.6))
	open_window(window)


func _open_journal() -> void:
	open_window(JournalWindow.new(state, quests, _way_to))


func _way_to(quest: String) -> String:
	var goal := quest_world.target(quest)
	if goal.is_finite():
		return QuestWorld.direction_text(region.player.global_position, goal)
	return "" if QuestLog.region(quest) == region.id else RegionStore.info(QuestLog.region(quest))["where"]


func _sleep(indoors := false) -> void:
	if _resting:
		return
	cinema.stop_following()
	_resting = true
	hud.fade_through(func() -> void:
		var hours := state.clock.sleep_hours()
		wildlife.clear()
		life.sleep_through(hours, indoors)
		save()
		_resting = false
		hud.say("Du hast %d Stunden geschlafen. %s" % [roundi(hours), state.clock.text()]))


## Bewusstlos: Jemand bringt die Figur zum Handelsposten. Das kostet Zeit und etwas Besitz.
func _pass_out() -> void:
	if _resting:
		return
	_resting = true
	state.vitals.health = 1.0
	cinema.stop_following()
	gold_work.stop_panning()
	region.player.stop_slide()
	pass_world.drop_load()
	hud.fade_through(func() -> void:
		horse.dismount()
		sled.leave()
		river.fishing.stop()
		river.canoe.drop()
		cave.leave()
		interiors.leave()
		wildlife.clear()
		state.clock.hours += 10.0
		state.vitals.load_state({"warmth": 70.0, "food": 45.0, "health": 45.0, "wet": 0.0})
		var lost_gold := state.gold * 0.2
		var lost_money := state.cents / 5
		state.gold -= lost_gold
		state.cents -= lost_money
		state.changed.emit()
		var spot := region.post.to_global(Vector3(0, 0, 6.2)) if region.post else Vector3(region.data.places[1]["x"], 0, region.data.places[1]["z"])
		region.travel_to_point(spot.x, spot.z)
		_resting = false
		save()
		hud.say("Jemand hat dich %s gefunden und hergebracht. Es fehlen %s und %s Gold." % ["verletzt im Schnee" if hunting.since_bite < 60.0 else "halb erfroren", Market.money(lost_money), Market.weight(lost_gold)]))


func _step_sound(_side: String, foot: Vector3, _direction: Vector3, speed: float) -> void:
	var kind := "ground"
	if region.underground:
		sounds.play("step_ground_%d" % (randi() % 4), clampf(0.16 + speed * 0.06, 0.16, 0.5))
		return
	var depth := region.data.water_depth_at(foot.x, foot.z)
	if depth > 0.08 and foot.y < region.data.height_at(foot.x, foot.z) + depth + 0.1:
		kind = "water"
	elif region.terrain.snow_depth_at(foot.x, foot.z) > 0.03:
		kind = "snow"
	sounds.play("step_%s_%d" % [kind, randi() % 4], clampf(0.16 + speed * 0.06, 0.16, 0.5))


func _find_options() -> Array[Dictionary]:
	var here := region.player.global_position
	var best: Interactable = null
	var nearest := INF
	var found_slide: Array[Dictionary] = []
	if region.player.is_sliding:
		found_slide.assign([{"text": "Anhalten", "call": region.player.stop_slide}] if region.player.toboggan else [])
		return found_slide
	var all: Array[Interactable] = []
	for place: Town in region.towns():
		all.append_array(place.interactables)
	if region.is_home():
		all.append_array([region.post.interactable, horse.interactable])
	all.append(sled.interactable)
	for entry: Interactable in all + gold_work.interactables + camp.interactables + river.interactables + pass_world.interactables + quest_world.interactables + cave.interactables + interiors.interactables + claims.interactables + finds.interactables + encounters.interactables + battles.interactables + wildlife.interactables():
		var distance := entry.position.distance_to(here)
		if distance < entry.radius and distance < nearest and not (entry.options.call() as Array).is_empty():
			nearest = distance
			best = entry
	var found: Array[Dictionary] = []
	if horse.is_ridden:
		return horse.interactable.options.call()
	if sled.is_ridden:
		return sled.interactable.options.call()
	if river.canoe.is_boarded:
		found.assign(river.fishing.options() + river.canoe.interactable.options.call())
		return found
	if best or not region.underground:
		found.assign(best.options.call() if best else river.fishing.options() if region.id == "north" else [] if not region.is_home() else gold_work.ground_options().slice(0, 1) + river.fishing.options() + gold_work.ground_options().slice(1))
	if found.is_empty() and not region.underground:
		found.assign(camp.wood_options())
	if state.backpack.has("toboggan") and not region.underground and found.size() < KEYS.size() and region.player.load_factor >= 1.0 and region.player.on_slope():
		found.append({"text": "Mit dem Schlitten abfahren", "call": _sled_down})
	if life.storm > 0.3 and not region.underground:
		var ready := state.backpack.has("shovel")
		if found.size() >= KEYS.size():
			found.resize(KEYS.size() - 1)
		found.append({"text": "Schneeloch graben und den Sturm abwarten", "call": _dig_in, "enabled": ready, "note": "" if ready else "Für ein Schneeloch brauchst du eine Schaufel."})
	return found


func _use(index: int) -> void:
	if gold_work.run:
		if index == 0 and gold_work.is_pan_finished():
			gold_work.stop_panning()
			if gold_work.can_wash_at(region.player.global_position):
				gold_work.start_panning()
		elif index == 1:
			gold_work.stop_panning()
			save()
		return
	if river.fishing.run:
		if index == 0:
			river.fishing.run.strike()
		elif index == 1:
			river.fishing.stop()
		return
	if _is_working() or index >= _options.size():
		return
	if _options[index].get("enabled", true):
		(_options[index]["call"] as Callable).call()


## Nur in Testversionen und auf dem eigenen Rechner: Der Browser-Test springt damit zu den Orten.
func _offer_tour() -> void:
	if not OS.has_feature("web"):
		return
	if OS.is_debug_build() or str(JavaScriptBridge.eval("location.hostname")) == "127.0.0.1":
		_tour = JavaScriptBridge.create_callback(func(arguments: Array) -> void:
			cinema.skip()
			region.travel_to_point(float(arguments[0]), float(arguments[1])))
		JavaScriptBridge.get_interface("window").set("klondikeTravel", _tour)
		_journey = JavaScriptBridge.create_callback(func(arguments: Array) -> void:
			cinema.skip()
			_travel(str(arguments[0]), 0))
		JavaScriptBridge.get_interface("window").set("klondikeJourney", _journey)


func _open_map() -> void:
	var marks: Array[Dictionary] = []
	for item in state.camp:
		marks.append({"x": item["x"], "z": item["z"], "kind": "camp"})
	for site in claims.sites:
		if site.claim.status != "none":
			marks.append({"x": site.global_position.x, "z": site.global_position.z, "kind": "claim"})
	for id: String in finds.spots:
		if FindsWorld.has_seen(state, id) or (id == "treasure" and finds.is_open(id)):
			marks.append({"x": finds.spots[id].x, "z": finds.spots[id].z, "kind": "goal" if id == "treasure" and not FindsWorld.is_done(state, id) else "find"})
	if region.is_home() and horse.is_owned():
		marks.append({"x": horse.global_position.x, "z": horse.global_position.z, "kind": "horse"})
	if sled.is_owned():
		marks.append({"x": sled.global_position.x, "z": sled.global_position.z, "kind": "sled"})
	if region.is_home() and river.canoe.is_owned():
		marks.append({"x": river.canoe.global_position.x, "z": river.canoe.global_position.z, "kind": "canoe"})
	for id in quests.active():
		var goal := quest_world.target(id)
		if goal.is_finite():
			marks.append({"x": goal.x, "z": goal.z, "kind": "goal"})
	var here := region.player.global_position
	marks.append_array(interiors.marks())
	if region.underground:
		here = interiors.outside() if region.indoors else cave.outside()
	marks.append({"x": here.x, "z": here.z, "kind": "player", "turn": region.player.model.global_rotation.y})
	var names: Array[Dictionary] = []
	for index: int in state.explored.places:
		names.append(region.data.places[index])
	for place: Town in region.towns():
		for label in place.labels():
			if state.explored.knows(label["x"], label["z"]):
				names.append(label)
	if region.post:
		names.append({"name": "Handelsposten", "x": region.post.global_position.x, "z": region.post.global_position.z, "below": true})
	open_window(MapWindow.new(state.explored, marks, names, RegionStore.info(region.id)["map"]))


## Deckt die Karte rund um die Figur auf und merkt sich gefundene Orte.
func _explore(delta: float) -> void:
	_look_around -= delta
	if _look_around > 0.0:
		return
	_look_around = 0.7
	if region.underground:
		return
	var here := region.player.global_position
	region.player.has_snowshoes = state.backpack.has("snowshoes")
	state.explored.reveal(here.x, here.z, Explored.sight(here.y - 25.0) * (1.7 if state.backpack.has("spyglass") else 1.0))
	var place := region.data.place_at(here.x, here.z)
	if place >= 0:
		state.explored.visit(place)
	_notice_moment()


## Ein neuer Rang wird groß angesagt.
func _watch_wealth(delta: float) -> void:
	_count -= delta
	if _count > 0.0 or cinema.is_announcing() or _conversation:
		return
	_count = 3.0
	var rank := Wealth.rise(state)
	if rank > 0:
		sounds.play("gold", 0.9)
		cinema.announce(Wealth.RANKS[rank][1], Wealth.RANKS[rank][2], 6.0)
		save()


func _show_place(place_name: String) -> void:
	if cinema.is_playing or cinema.is_announcing():
		return
	for index in region.data.places.size():
		if region.data.places[index]["name"] == place_name and not state.explored.places.has(index):
			return
	%Place.text = place_name
	if _place_fade:
		_place_fade.kill()
	_place_fade = create_tween()
	_place_fade.tween_property(%Place, "modulate:a", 1.0, 0.8)
	_place_fade.tween_interval(3.0)
	_place_fade.tween_property(%Place, "modulate:a", 0.0, 1.5)


func _process(delta: float) -> void:
	if region == null or not region.is_built:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Esc gibt im Browser zuerst nur die Maus frei. Dann soll das Menü erscheinen.
	if _was_captured and not captured and not _menu.visible and _window == null and _conversation == null:
		if cinema.is_playing:
			cinema.skip()
		_open_menu()
	_was_captured = captured
	_stats.visible = Settings.show_stats
	if Settings.show_stats:
		_stats.text = _stats_text()
	_watch_speed(delta)
	cinema.visible = not (_menu.visible or _window or _conversation)
	if not _resting:
		score.wander(state.clock.is_night(), delta)
	if not cinema.visible or cinema.is_playing:
		return
	state.played += delta
	_since_save += delta
	if _since_save > AUTOSAVE_SECONDS and not gold_work.is_busy():
		save()
	_explore(delta)
	state.business.advance(state.clock.hours, state, life.weather)
	_watch_wealth(delta)
	hud.make_room(cinema.is_announcing())
	hud.show_day(life.describe())
	hud.show_vitals(state.vitals)
	hud.show_quest(_quest_line())
	_show_compass()
	if not region.is_home():
		# Zu Hause wird weitergearbeitet.
		state.claims.advance(_home_hours if _home_hours > 0.0 else state.clock.hours, state.clock.hours, state)
		_home_hours = state.clock.hours
	hud.show_sight(hunting.reload_share() if hunting.is_aiming else -1.0, state.backpack.count("cartridges"))
	sounds.loop("pan", 0.5 * clampf(gold_work.run.speed / 1.5, 0.0, 1.0) if gold_work.run and not gold_work.run.is_done() else 0.0, delta)
	sounds.loop("glide", 0.5 * clampf(region.player.ground_speed() / DogTeam.GALLOP, 0.0, 1.0) if sled.is_ridden or region.player.toboggan else 0.0, delta)
	if gold_work.run:
		_hint.hide()
		%Place.modulate.a = 0.0
		hud.set_pan_text(_pan_text())
	elif river.fishing.run:
		_hint.hide()
		hud.set_pan_text(river.fishing.text())
	else:
		_options.clear()
		if not _is_working() and not hunting.is_aiming and not cinema.is_following:
			_options = _find_options()
		if _options.size() > 0:
			_hint.hide()
		hud.show_options(_options)


func _unhandled_input(event: InputEvent) -> void:
	if region == null or not region.is_built or _menu.visible or _window or _conversation:
		return
	if cinema.is_playing:
		if event.is_action_pressed("steady") or event.is_action_pressed("use") or event.is_action_pressed("menu") or event.is_action_pressed("ui_accept"):
			cinema.skip()
		return
	if event.is_action_pressed("cinema") and not _is_working() and not region.underground:
		if cinema.is_following:
			cinema.stop_following()
		else:
			cinema.start_following()
		return
	if cinema.is_following and (event.is_action_pressed("use") or event.is_action_pressed("aim") or event.is_action_pressed("menu")):
		cinema.stop_following()
		return
	if event.is_action_pressed("menu"):
		_open_menu()
	elif event.is_action_pressed("inventory") and not _is_working():
		_open_backpack()
	elif event.is_action_pressed("journal") and not _is_working():
		_open_journal()
	elif event.is_action_pressed("map") and not _is_working():
		_open_map()
	elif event.is_action_pressed("whistle") and not horse.is_ridden and not sled.is_ridden and not river.canoe.is_boarded and not region.underground and not _resting:
		_whistle()
	else:
		for i in KEYS.size():
			if event.is_action_pressed(KEYS[i]):
				_hint.hide()
				_use(i)


## Wer zuletzt geritten oder gefahren wurde, hört auf den Pfiff.
func _whistle() -> void:
	var has_horse := region.is_home() and horse.is_owned()
	if not has_horse and not sled.is_owned():
		return
	sounds.play("whistle", 0.5, 0.03)
	if sled.is_owned() and (not has_horse or state.flags.get("mount", "") == "sled"):
		sled.whistle()
	else:
		horse.whistle()


func _show_compass() -> void:
	var goal := NAN
	var active := quests.active()
	if not active.is_empty():
		var at := quest_world.target(active[-1])
		if at.is_finite():
			at -= region.player.global_position
			goal = atan2(at.x, -at.z)
	hud.show_compass(-region.camera_rig.yaw, goal)


## Der zuletzt angenommene Auftrag mit Richtung.
func _quest_line() -> String:
	var active := quests.active()
	if active.is_empty():
		return ""
	return "%s\n%s" % [quests.current(active[-1])["text"], _way_to(active[-1])]


func _pan_text() -> String:
	if gold_work.is_pan_finished():
		return "%s\n[E]  nächste Pfanne     [F] oder loslaufen: aufstehen" % gold_work.result_text()
	return "Lass die Maus gleichmäßig kreisen (oder halte die Leertaste)\n[F]  abbrechen"


func _stats_text() -> String:
	var size := Vector2(get_window().size) * get_viewport().scaling_3d_scale
	return "%d Bilder pro Sekunde\nGrafik: %s%s, %d × %d\n%d Tsd. Dreiecke, %d Aufrufe" % [
		Engine.get_frames_per_second(), Quality.NAMES[Settings.quality], " (automatisch)" if Settings.auto_quality else "",
		size.x, size.y, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]


func _watch_speed(delta: float) -> void:
	if not Settings.auto_quality or _menu.visible or _window:
		return
	# Hänger durch Tabwechsel nicht mitzählen.
	if delta > 0.5:
		_sample_time = -1.0
		_sample_frames = 0
		return
	_sample_time += delta
	if _sample_time <= 0.0:
		return
	_sample_frames += 1
	if _sample_time >= SAMPLE_SECONDS:
		var better := Quality.advise(Settings.quality, _sample_frames / _sample_time)
		_sample_time = -2.0
		_sample_frames = 0
		if better != Settings.quality:
			Settings.set_quality(better, true)


func _setup_menu() -> void:
	_choice.add_item("Automatisch")
	for level_name in Quality.NAMES:
		_choice.add_item(level_name)
	_choice.select(0 if Settings.auto_quality else Settings.quality + 1)
	_choice.item_selected.connect(func(index: int) -> void:
		if index == 0:
			Settings.set_quality(Settings.quality, true)
		else:
			Settings.set_quality((index - 1) as Quality.Level))
	%StatsToggle.button_pressed = Settings.show_stats
	%StatsToggle.toggled.connect(Settings.set_show_stats)
	%Volume.value = Settings.volume
	%Volume.value_changed.connect(Settings.set_volume)
	for level in Vitals.DIFFICULTIES:
		%DifficultyChoice.add_item(level)
	%DifficultyChoice.select(state.difficulty)
	%DifficultyChoice.item_selected.connect(func(index: int) -> void: state.difficulty = index)
	%Music.value = Settings.music
	%Music.value_changed.connect(Settings.set_music)
	%FilmToggle.button_pressed = Settings.film
	%FilmToggle.toggled.connect(Settings.set_film)
	%WinterToggle.button_pressed = Settings.winter
	%WinterToggle.toggled.connect(Settings.set_winter)
	%TravelChoice.item_selected.connect(func(index: int) -> void:
		_close_menu()
		cave.leave()
		interiors.leave()
		river.fishing.stop()
		river.canoe.drop()
		sled.leave()
		region.travel_to(index)
		%TravelChoice.select(-1))
	%MenuButton.pressed.connect(_open_menu)
	%Resume.pressed.connect(_close_menu)
	%Quit.pressed.connect(func() -> void:
		save()
		get_tree().change_scene_to_file(START_SCREEN))


func _open_menu() -> void:
	_pause()
	_menu.show()


func _close_menu() -> void:
	_menu.hide()
	_resume()


func _pause() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_captured = false
	controls.release_all()
	region.process_mode = Node.PROCESS_MODE_DISABLED


func _resume() -> void:
	region.process_mode = Node.PROCESS_MODE_INHERIT
	if not controls.touch_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
