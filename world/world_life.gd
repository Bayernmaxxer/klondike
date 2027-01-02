class_name WorldLife
extends Node
## Lässt die Zeit laufen: Tageslicht, Wetter, Wärme und Hunger der Figur, Feuer und Umgebungsgeräusche.

signal message(text: String)
signal passed_out
signal storm_began
signal storm_ended

const NAP_STEP := 0.25

var state: GameState
var region: CreekRegion
var camp: Camp
var sounds: Sounds
var weather: Weather
## Aktuelle Außentemperatur in Grad.
var temperature := 0.0

## Im Vorspann steht die Zeit still und das Licht zeigt diese Stunde.
var film_hour := -1.0
## Im Vorspann ist der Himmel immer klar, sonst gilt das echte Wetter.
var film_clear := false

var _now := {}
var _sense := 0.0
var _creek_volume := 0.0
var _mending := false
var _last_warning := ""
var _warn_wait := 0.0
var _fill := 0.0
var _wolf_wait := 60.0
var _lantern := OmniLight3D.new()
## Stärke des Sturms und der Böe gerade jetzt, 0 bis 1.
var storm := 0.0
var gust := 0.0
var _gust_time := 0.0
## Der Sturm, vor dem schon gewarnt wurde, und ob er gerade tobt.
var _warned := -1.0
var _raging := false


func setup(new_region: CreekRegion, new_state: GameState, new_camp: Camp, new_sounds: Sounds) -> void:
	region = new_region
	state = new_state
	camp = new_camp
	sounds = new_sounds
	weather = Weather.new(state.gold_seed)
	_lantern.light_color = Color(1.0, 0.70, 0.38)
	_lantern.omni_range = 13.0
	_lantern.omni_attenuation = 1.1
	_lantern.position = Vector3(-0.35, 1.05, 0.45)
	region.player.model.add_child(_lantern)
	_update_surroundings()
	region.daylight.show_time(state.clock.hour(), state.clock.day(), _now, Settings.winter, 99.0)


## Werte des Wetters gerade jetzt.
func weather_now() -> Dictionary:
	return _now


func describe() -> String:
	var kind := weather.kind_at(state.clock.hours)
	var word: String = Weather.NAMES[kind]
	if not Settings.winter:
		word = {"snow": "Regenwolken", "storm": "Sturm"}.get(kind, word)
	return "%s  ·  %d °C, %s" % [state.clock.text(), roundi(temperature), word]


## Umgebung der Figur für die Berechnung von Wärme und Hunger.
func surroundings() -> Dictionary:
	var here := region.player.global_position
	if region.indoors:
		return {"temperature": 15.0, "wind": 0.0, "water": 0.0, "fire": 0.75, "shelter": 1.0, "clothing": state.clothing(), "running": false}
	if region.underground:
		return {"temperature": -4.0, "wind": 0.0, "water": 0.0, "fire": 0.0, "shelter": 0.0, "clothing": state.clothing(), "running": region.player.ground_speed() > 3.5}
	return {
		"temperature": temperature, "wind": _now["wind"], "water": region.player.water_depth(),
		"fire": camp.fire_near(here), "shelter": camp.shelter_near(here), "clothing": state.clothing(),
		"running": (region.player.ground_speed() > 3.5 or region.player.load_factor < 1.0) and not region.player.is_sliding and region.player.horse == null and region.player.canoe == null and region.player.sled == null,
	}


## Schlafen: Zeit überspringen und in kleinen Schritten nachrechnen.
func sleep_through(hours: float, indoors := false, dug_in := false) -> void:
	var around := surroundings()
	var left := hours
	while left > 0.0:
		var step := minf(NAP_STEP, left)
		left -= step
		state.clock.hours += step
		_update_surroundings()
		around["temperature"] = temperature
		around["wind"] = _now["wind"]
		around["fire"] = 1.0 if indoors else camp.fire_near(region.player.global_position)
		if indoors:
			around["shelter"] = 1.0
		if dug_in:
			# Im Schnee ist es windstill und wird nicht kälter als knapp unter null.
			around["shelter"] = 1.0
			around["temperature"] = maxf(temperature, -5.0)
		around["resting"] = true
		state.vitals.update(step, around, state.difficulty)
		camp.burn(step)
		for sluice in state.sluices:
			sluice.update(step * GameClock.SECONDS_PER_HOUR)
		if region.terrain.winter and _now["snow"] > 0.1:
			region.snow.tracks.fallen += step * _now["snow"] * 0.8
	region.daylight.show_time(state.clock.hour(), state.clock.day(), _now, Settings.winter, 99.0)


func _process(delta: float) -> void:
	if state == null:
		return
	if film_hour >= 0.0:
		var sky: Dictionary = Weather.TABLE["clear"] if film_clear else _now
		region.daylight.show_time(film_hour, state.clock.day(), sky, Settings.winter, delta, true)
		region.snow.set_weather(0.0 if film_clear else sky["snow"], 0.3 if film_clear else sky["wind"])
		_lantern.hide()
		return
	var hours := delta / GameClock.SECONDS_PER_HOUR
	state.clock.advance(delta)
	state.demand.advance(state.clock.hours)
	_update_surroundings()
	region.daylight.show_time(state.clock.hour(), state.clock.day(), _now, Settings.winter, delta)
	var dusk := 1.0 - smoothstep(0.0, 0.22, region.daylight.elevation(state.clock.sun()))
	for town: Town in region.towns():
		town.set_dusk(dusk)
	if region.underground:
		dusk = 0.0 if region.indoors else 1.0
	_lantern.visible = dusk > 0.05 and state.backpack.has("lantern")
	_lantern.light_energy = (3.2 if region.underground else 1.5) * dusk
	_lantern.omni_range = 19.0 if region.underground else 13.0
	camp.burn(hours)
	state.vitals.update(hours, surroundings(), state.difficulty)
	_blow(delta)
	region.player.strength = state.vitals.speed_factor() * headwind()
	region.snow.set_weather(_now["snow"], _now["wind"], storm * (0.55 + 0.45 * gust))
	_fill += hours * _now["snow"] * 0.8 * (1.0 + 1.5 * storm)
	if _fill > 0.002 and region.terrain.winter:
		region.snow.tracks.snow_on(_fill)
		_fill = 0.0
	_warn(delta)
	if state.vitals.healing > Vitals.MEND and state.vitals.health < 80.0 and not region.underground:
		if not _mending:
			_mending = true
			message.emit("Am Feuer kommst du wieder zu Kräften. Bleib einfach stehen.")
	elif state.vitals.healing <= 0.0:
		_mending = false
	_listen(delta)
	if state.vitals.is_down():
		passed_out.emit()


func _update_surroundings() -> void:
	_now = weather.at(state.clock.hours)
	temperature = weather.temperature(state.clock.hours, Settings.winter)
	var info := RegionStore.info(region.id)
	temperature += float(info.get("warmth", 0.0))
	_now["wind"] += float(info.get("wind", 0.0))
	if region.id == "chilkoot" and region.player:
		# Oben am Pass pfeift es und ist kälter als im Tal.
		var high := smoothstep(110.0, 265.0, region.player.global_position.y)
		_now["wind"] += 1.1 * high
		temperature -= 6.0 * high


## Böen: Der Sturm holt Luft und schlägt wieder zu. Dabei schwankt auch die Sicht.
func _blow(delta: float) -> void:
	storm = 0.0 if region.underground else Weather.force(_now["wind"])
	_gust_time += delta
	gust = clampf(0.5 + 0.34 * sin(_gust_time * 0.55) + 0.24 * sin(_gust_time * 1.37 + 1.3) + 0.12 * sin(_gust_time * 3.1), 0.0, 1.0)
	if storm > 0.0 and film_hour < 0.0:
		region.daylight.thicken(lerpf(1.0, lerpf(0.75, 1.9, gust), storm))
	_watch_storms()


## Gegen den Wind kommt man im Sturm nur mühsam voran, mit ihm im Rücken fast wie sonst.
func headwind() -> float:
	if storm <= 0.0:
		return 1.0
	var way := Vector3(region.player.velocity.x, 0, region.player.velocity.z).normalized()
	return 1.0 - storm * (0.08 + (0.20 + 0.22 * gust) * maxf(0.0, -way.dot(Snow.WIND)))


func _watch_storms() -> void:
	var now := state.clock.hours
	var next := weather.next_storm(now)
	var ahead: float = next["start"] - now
	if ahead > 0.0:
		if _raging:
			_raging = false
			storm_ended.emit()
		if ahead < (Luxury.BAROMETER_HOURS if Luxury.has(state, "barometer") else 1.5) and _warned != next["start"]:
			_warned = next["start"]
			message.emit("Dein Barometer fällt: In etwa %d Stunden kommt ein Schneesturm." % maxi(1, roundi(ahead)) if Luxury.has(state, "barometer")
				else "Der Himmel wird bleigrau und der Wind dreht. Da zieht ein Schneesturm auf. Such dir bald Schutz.")
	elif not _raging and ahead < -0.3:
		_raging = true
		_warned = next["start"]
		storm_began.emit()


## Stunden, bis der Sturm vorbei ist. 0 = gerade keiner.
func storm_left() -> float:
	var next := weather.next_storm(state.clock.hours)
	return next["end"] - state.clock.hours if next["start"] <= state.clock.hours else 0.0


func _warn(delta: float) -> void:
	_warn_wait -= delta
	var text := state.vitals.warning()
	if text != _last_warning or (text and _warn_wait <= 0.0):
		_last_warning = text
		_warn_wait = 75.0
		if text:
			message.emit(text)


func _listen(delta: float) -> void:
	_sense -= delta
	var here := region.player.global_position
	if _sense <= 0.0:
		_sense = 0.4
		_creek_volume = 0.0
		for ring: float in [] if region.underground else [1.0, 6.0, 14.0, 26.0]:
			for i in 8:
				var spot := Vector2.from_angle(TAU * i / 8.0) * ring
				if region.data.water_depth_at(here.x + spot.x, here.z + spot.y) > 0.1:
					_creek_volume = maxf(_creek_volume, 0.42 * (1.0 - ring / 34.0))
	var roar := smoothstep(1.6, 4.0, _now["wind"])
	if region.underground:
		sounds.loop("creek", 0.0, delta)
		sounds.loop("fire", 0.28 if region.indoors else 0.0, delta)
		sounds.loop("wind", 0.05, delta)
		# In einer Hütte hört man ihn durch die Wände.
		sounds.loop("storm", 0.16 * smoothstep(1.6, 4.0, _now["wind"]) if region.indoors else 0.0, delta)
		return
	sounds.loop("creek", _creek_volume, delta)
	sounds.loop("wind", (0.10 + 0.12 * _now["wind"]) * (1.0 - 0.7 * roar), delta)
	sounds.loop("storm", (0.42 + 0.3 * gust) * roar, delta)
	sounds.loop("fire", 0.55 * camp.fire_near(here), delta)
	# Nachts heulen in der Ferne manchmal Wölfe.
	if state.clock.is_night():
		_wolf_wait -= delta
		if _wolf_wait <= 0.0:
			_wolf_wait = randf_range(70.0, 200.0)
			sounds.play("wolf", randf_range(0.10, 0.25), 0.1)
