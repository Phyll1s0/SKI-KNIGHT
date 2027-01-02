extends "res://tests/PatrolRider.gd"

# Follow the next warm lantern with the same movement controls as the
# long runs. The ordinary main route tests still visit every old stop.
const Bearings := preload("res://scripts/systems/AscentGuide.gd")
const Seals := preload("res://scripts/systems/TrailRelics.gd").SEALS


func _light(target: String) -> void:
	if failed: return
	var gate = map.active.gates.get("lamp_" + target)
	var next := Bearings.ridge(map, p.global_position)
	if not gate or not gate.mouth.leads_uphill or next.get("key", "") != "lamp_" + target:
		_fail("expected the map and the lamp for " + target + " instead of " + next.get("title", "no sign"))
		return
	await door(target, true, true)


func _by_hand(flag: String) -> void:
	if failed: return
	var box = map.active.marks[flag]
	var sentry: String = Seals[flag][0]
	var stop: Dictionary = map.active.route.stops.filter(func(s): return s.flag == flag).front()
	await _approach(stop.place)
	if failed: return
	for attempt in 3:
		if InteractionFocus.focused != box or GameManager.has_story_flag(sentry):
			_fail("lost the guarded cache " + flag)
			return
		trip._hold([KEY_F])
		await trip._frames(62)
		trip._hold([])
		await trip._frames(10)
		if GameManager.has_story_flag(flag) and not GameManager.has_story_flag(sentry):
			print("OPENED_BY_HAND ", flag, " attempt=", attempt + 1)
			return
		await _approach(stop.place)
		if failed: return
	_fail("could not work the latch by hand at " + flag)


func pine() -> void:
	await _light("post_yard")
	await use("post_sled_away", false)
	await door("timber_cut")
	await _light("sled_shop")
	await _by_hand("post_sled_runner")
	await _light("post_yard")
	await use("post_sled_away")
	await _light("white_mail")
	if failed: return
	var turn := Bearings.ridge(map, p.global_position)
	if turn.get("key", "") != "post_delivery":
		_fail("missing handover")
		return
	await coast(map.active.get_node("Postmistress").position.x - 69)
	if failed: return
	await trip._tap(KEY_F)
	await trip._frames(14)
	if not GameManager.has_story_flag("post_sled_delivered"):
		_fail("no receipt for the red sled")


func rime() -> void:
	await _light("horsehead")
	await use("rime_raised", false)
	await _light("standpipe")
	await _by_hand("rime_gauge")
	await _light("head_gate")
	await use("rime_inlet")
	await _light("horsehead")
	await use("rime_raised")
	await _light("loop_pool")
	await use("rime_balanced")
	await _light("silt_mouth")


func abbey(_miss := false) -> void:
	await _light("weather_tower")
	await use("abbey_veered", false)
	await _light("wind_vane_room")
	await _by_hand("abbey_vane")
	await _light("sail_spindle")
	await use("wind_pivot_free")
	await _light("weather_tower")
	await use("abbey_veered")
	await _light("singing_roof")
	await use("wake_bell_moving")
	await _light("wake_arch")
