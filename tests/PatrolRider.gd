extends RefCounted

# A rider, not a teleporter. Only the ski, brake, jump, sword and use keys
# control movement. All waypoints are visible stations on the authored piste.
var trip
var map
var start := 0
var complete := false
var failed := false
var p: CharacterBody2D
var _strike := -100
var _hop := -100
var _last := 0


func attach(host, all_stops: bool) -> void:
	trip = host
	p = host.rider
	map = p.get_parent()
	complete = all_stops
	start = Engine.get_physics_frames()
	_last = start


func _fail(why: String) -> void:
	if failed:
		return
	failed = true
	var coords: String = str(p.position) if is_instance_valid(p) else "gone"
	print("RIDGE_FAIL ", why, " at ", coords, " in ", GameManager.current_room_id, " hp ", GameManager.player_hp)
	trip._hold([])
	trip.failures.append(why)


func _aim(x: float, keys: Array) -> void:
	var frame := Engine.get_physics_frames()
	for actor in map.active.actors.values():
		if not is_instance_valid(actor) or actor._is_dead or actor.is_in_group("pass_elite"):
			continue
		var ahead: float = (actor.global_position.x - p.global_position.x) * signf(p.velocity.x)
		if actor.is_in_group("air_patrol"):
			if ahead > 0 and ahead < 110 and frame - _strike > 24:
				_strike = frame
		elif ahead > 0 and ahead < clampf(absf(p.velocity.x) * 0.30, 85, 195) and p.is_on_floor():
			_hop = frame
	for check in map.active.activities:
		var dx: float = check.pos.x - p.global_position.x
		var direction := signf(x - p.position.x)
		var approach := dx * direction
		if approach < 0 or approach > 290 or direction * p.velocity.x < 18:
			continue
		if check.kind == "hammer":
			var head: Vector2 = check.obj.head() - p.global_position
			if head.x * direction > 0 and head.x * direction < 132 and absf(head.y) < 81 and frame - _strike > 28:
				_strike = frame
		elif check.kind in ["log", "crystal"] and not check.down:
			if approach < 88 + absf(p.velocity.x) * 0.073 and frame - _strike > 24:
				_strike = frame
			elif (
				approach > 130
				and approach < 155
				and int(check.pos.x) % 3 == 1
				and frame - _hop > 84
				and p.is_on_floor()
			):
				_hop = frame
		elif check.kind == "rise" and approach < 115 and frame - _strike > 24:
			_strike = frame
		elif check.kind == "bell" and not check.down and approach < 100 and frame - _strike > 24:
			_strike = frame
	if frame - _hop < 18:
		keys.append(KEY_SPACE)
	if frame - _strike < 3:
		keys.append(KEY_J)


func coast(x: float, radius := 12.0) -> void:
	if failed:
		return
	var bound := ceili(absf(x - p.position.x) / 2.7) + 425
	var stall := 0
	var prev := p.position
	for k in bound:
		if not is_instance_valid(p) or p._is_dead:
			_fail("lost before %.0f" % x)
			return
		var dx := x - p.position.x
		var v := p.velocity.x
		if absf(dx) < radius and absf(v) < 44 and p.is_on_floor():
			break
		var keys := [KEY_D if dx > 0 else KEY_A]
		if p.is_on_floor() and dx * v > 0 and absf(v) > 44 and v * v / 1730 > absf(dx) - 7:
			keys = [KEY_S]
		var watch = map.active.actors.get("rain_watch")
		if is_instance_valid(watch) and absf(p.global_position.x-watch.global_position.x)<652 and absf(v)>205:
			keys = [KEY_S]
		_aim(x, keys)
		trip._hold(keys)
		await trip._frames(1)
		stall = stall + 1 if is_instance_valid(p) and prev.distance_to(p.position) < 0.15 else 0
		if not is_instance_valid(p) or stall > 75:
			break
		prev = p.position
	trip._hold([KEY_S])
	await trip._frames(10)
	if not is_instance_valid(p) or absf(p.position.x - x) > maxf(28, radius):
		_fail("skis blocked before %.0f" % x)


func _land(x: float, lift: bool = false) -> void:
	if failed:
		return
	var dx := x - p.position.x
	var dir := KEY_D if dx > 0 else KEY_A
	if not lift:
		await trip._hop(dir, 31)
	for tick in 135:
		dx = x - p.position.x
		if tick > 3 and p.is_on_floor() and not lift:
			break
		if absf(dx) < 26:
			break
		var steering := KEY_D if dx > 0 else KEY_A
		if p.velocity.x * dx > 0 and absf(dx) < 60:
			steering = KEY_A if dx > 0 else KEY_D
		trip._hold([steering])
		await trip._frames(1)
	await coast(x)


func _approach(place: Vector2) -> void:
	if failed:
		return
	var field: Dictionary = map.active.route
	if p.is_on_floor() and (p.position - field.origin + Vector2.DOWN * 24).distance_to(place) < 16:
		await coast(place.x)
		return
	for section in field.sections:
		if not section.has("landing") or section.landing.distance_to(place) > 46:
			continue
		if section.has("steps"):
			# A missed landing has a lower return. Skate back to the foot of
			# the staircase and take the second approach from nearer the lip.
			var reached := false
			for attempt in 2:
				for j in section.steps.size():
					var target: Vector2 = section.steps[j]
					if j == 0:
						await coast(target.x)
						if failed: return
						if p.position.y - field.origin.y > target.y + 2:
							await trip._hop(KEY_S, 27)
							await coast(target.x)
					else:
						var previous: Vector2 = section.steps[j - 1]
						var takeoff := 72.0 if attempt == 0 else 98.0
						await coast(previous.x + signf(target.x - previous.x) * takeoff)
						await _land(target.x)
					if failed: return
					reached = p.position.y - field.origin.y <= target.y
					if not reached:
						print("MISSED_STEP ", field.id, " ", target, " ", p.position - field.origin)
						break
				if reached: break
			if not reached:
				_fail("staircase in " + field.id)
				return
		elif section.has("lower"):
			await coast(section.lower.x)
			if failed:
				return
			if section.act != map.book.WINCH:
				trip._hold([KEY_SPACE])
				await trip._frames(13)
			for step in 330:
				var lip := 22.0 if section.act == map.book.WINCH else 30.0
				if p.position.y <= field.origin.y + section.upper.y - lip:
					break
				await trip._frames(1)
			await _land(place.x, true)
		else:
			var end: Vector2 = section.bridge[0] if p.position.x < place.x else section.bridge[-1]
			await coast(end.x + 54 * signf(place.x - end.x))
			if failed:
				return
			await trip._hop(KEY_D if p.position.x < place.x else KEY_A, 24)
		break
	await coast(place.x)
	if not failed and absf(p.position.y - field.origin.y - place.y + 24) > 55:
		_fail("wrong level: wanted %s at %.0f" % [place, field.origin.y])


func use(flag: String, expect := true) -> void:
	if failed:
		return
	var info := {}
	for item in map.active.route.stops:
		if item.flag == flag:
			info = item
	if info.is_empty():
		_fail("missing stop " + flag)
		return
	if info.has("sentry") and not map.active.marks[flag]._unlatched():
		await _purse_duel(info)
		if failed:
			return
	await _approach(info.place)
	if failed:
		return
	if info.kind == "scale":
		trip._hold([KEY_S])
	else:
		await trip._tap(KEY_F)
	await trip._frames(16)
	var claimed := StoryLogManager.is_read(flag) if info.kind == "plate" else GameManager.has_story_flag(flag)
	if claimed != expect:
		_fail("use " + flag + " focused " + str(InteractionFocus.focused))


func _purse_duel(info: Dictionary) -> void:
	var box = map.active.marks[info.flag]
	var foe = map.active.actors[info.sentry]
	var attack := -60
	var leap := -60
	for i in ceili(absf(foe.position.x - p.position.x) / 2.7) + 900:
		if p._is_dead or not is_instance_valid(foe) or box._unlatched():
			break
		var gap: Vector2 = foe.global_position - p.global_position
		var distance := absf(gap.x)
		var toward := KEY_D if gap.x > 0 else KEY_A
		var away := KEY_A if gap.x > 0 else KEY_D
		var speed := p.velocity.x * signf(gap.x)
		var keys := [toward]
		if distance < 420:
			if distance < 53 and i - attack > 6:
				keys = [away]
			elif gap.x * p._facing > 0 and (distance < 83 or speed > 0 and speed * speed / 1920 > distance - 74):
				keys = [KEY_S] if p.is_on_floor() else [away] if speed > 65 else []
			var surge: bool = foe.scene_file_path.ends_with("/EchoShell.tscn") and (
				(foe.state == foe.Beat.RAISE and foe.age > 0.32) or (foe.state == foe.Beat.RING and foe.age > 0.21))
			if (gap.y < -76 or surge) and distance < 215 and p.is_on_floor() and i - leap > 29:
				leap = i
			if i - leap < 23:
				keys.append(KEY_SPACE)
			if distance < 108 + maxf(0.0, speed * 0.07) and absf(gap.y) < 62 and i - attack >= 33:
				keys = [toward, KEY_J] + ([KEY_SPACE] if i - leap < 23 else [])
				attack = i
		else:
			_aim(foe.global_position.x, keys)
		trip._hold(keys)
		await trip._frames(1)
	trip._hold([])
	if p._is_dead or not box._unlatched():
		_fail("failed to free " + info.flag)


func ride_winch(trace: Dictionary) -> void:
	if failed: return
	await coast(trace.low.x)
	if failed: return
	trip._hold([KEY_S])
	for tick in 245:
		await trip._frames(1)
		if p.is_on_floor() and absf(p.position.y - map.active.route.origin.y + 24 - trace.high.y) < 7:
			return
	_fail("missed return lift in " + map.active.route.id)


func mail_hoist(trace: Dictionary) -> void:
	const Terrain := preload("res://scripts/patrol/Relief.gd")
	var dock := Terrain.foot(trace.near, trace.heel.x)
	trip._hold([])
	for tick in 230:
		await trip._frames(1)
		var here: Vector2 = p.position - map.active.route.origin + Vector2.DOWN * 24
		if p.is_on_floor() and absf(here.y - dock.y) < 7 and absf(here.x - dock.x) < 74:
			return
	_fail("missed the postal hoist at " + str(p.position))


func climb_turn(trace: Dictionary) -> void:
	if failed: return
	var hill: Node2D = map.active
	if hill.to_local(p.global_position).y <= trace.door.y + 48:
		return
	if GameManager.has_story_flag(trace.flag):
		await ride_winch(trace)
		return
	await coast(trace.heel.x)
	if failed: return
	if trace.mail:
		await mail_hoist(trace)
		return
	trip._hold([KEY_SPACE])
	for tick in 115:
		await trip._frames(1)
		if tick == 37: trip._hold([])
		if tick > 3 and p.is_on_floor(): break
	var here := hill.to_local(p.global_position + Vector2.DOWN * 24)
	var lip: Vector2 = trace.near[0 if trace.side > 0 else -1]
	if here.y > lip.y + 54:
		_fail("lost the updraft in %s at %s" % [hill.route.id, here])
		return
	if not trace.middle.is_empty():
		await _crest_step(hill, trace.side, lip, trace.middle)
		if failed: return
		lip = trace.middle[0 if trace.side > 0 else -1]
	await _crest_step(hill, trace.side, lip, trace.far)


func _crest_step(hill: Node2D, side: int, lip: Vector2, target: PackedVector2Array) -> void:
	await coast(lip.x + side * 111)
	if failed: return
	var steer := KEY_A if side > 0 else KEY_D
	trip._hold([steer])
	for tick in 75:
		await trip._frames(1)
		if (p.position.x - lip.x) * side < 38: break
	await trip._hop(steer, 28)
	trip._hold([steer])
	for tick in 78:
		await trip._frames(1)
		if p.is_on_floor(): break
	var here := hill.to_local(p.global_position + Vector2.DOWN * 24)
	if here.y > target[-1 if side > 0 else 0].y + 12:
		_fail("missed the split in %s at %s" % [hill.route.id, here])


func descend_turn(trace: Dictionary) -> void:
	if failed: return
	var steer := KEY_D if trace.side > 0 else KEY_A
	var hill: Node2D = map.active
	trip._hold([steer])
	var shelf := false
	for tick in 410:
		await trip._frames(1)
		if not p.is_on_floor(): continue
		var feet := hill.to_local(p.global_position + Vector2.DOWN * 24)
		if feet.y < trace.door.y + 120: continue
		if feet.y > trace.heel.y - 94:
			if (feet.x - trace.heel.x) * trace.side > 50:
				_fail("overshot the foot of the shaft in " + hill.route.id)
				return
			break
		shelf = true
	await coast(trace.heel.x, 64.0)
	if not shelf or not GameManager.has_story_flag(trace.flag):
		_fail("missed the middle bank or the switch in " + hill.route.id)


func door(target: String, expect := true, lamp := false) -> void:
	if failed:
		return
	var key := "lamp_" + target if lamp else target
	if not map.active.gates.has(key):
		_fail("no link " + target)
		return
	var gate = map.active.gates[key]
	var previous: String = map.active.route.id
	if gate.connection.has("turn"):
		await climb_turn(map.active.route.switchback)
	await _approach(gate.connection.place)
	if failed:
		return
	if InteractionFocus.focused != gate:
		_fail("cannot reach " + target + ", instead " + str(InteractionFocus.focused))
		return
	var transit := 190 if gate.connection.has("tram") else 114
	await trip._tap(KEY_F)
	if target in ["east", "west"] and expect:
		return
	for tick in transit:
		if not p.is_traversing_depth() and p.is_on_floor():
			break
		await trip._frames(1)
	if map.active.route.id != target if expect else map.active.route.id != previous:
		_fail("cannot travel to " + target)
		return
	if expect and lamp:
		var back = map.active.gates.get("lamp_" + previous)
		if not back or back.locked() or p.global_position.distance_to(back.global_position) > 60:
			_fail("no matching return at " + target)
			return
	if expect:
		const PAD := preload("res://scripts/patrol/Relief.gd").PAD
		var bounds: Rect2 = map.active.view
		var x := p.global_position.x
		if x - bounds.position.x < PAD or bounds.end.x - x < PAD:
			var left := x > bounds.get_center().x
			if p.sprite.flip_h != left or (p._facing < 0) != left:
				_fail("skis or sword face the wall on arrival at " + target)
				return
		var now := Engine.get_physics_frames()
		print(
			"RIDGE ", previous, " > ", target, " hp ", GameManager.player_hp, " ", now - _last, " ", now - start
		)
		_last = now
		if map.active.route.has("switchback") and map.active.route.switchback.down \
				and map.active.gates[previous].connection.has("turn"):
			await descend_turn(map.active.route.switchback)
			if failed: return
		if complete and GameManager.player_hp < GameManager.player_max_hp:
			var fire = map.active.marks.get("rest_" + target)
			if is_instance_valid(fire):
				await coast(fire.position.x)
				if failed: return
				await trip._tap(KEY_F)
				await trip._frames(30)
				if not fire.get_tree().paused or GameManager.player_hp != GameManager.player_max_hp:
					_fail("missed shelter in " + target)
					return
				await trip._tap(KEY_ESCAPE)
	else:
		await trip._frames(17)


func guard(flag: String, side := 1) -> void:
	if failed or GameManager.has_story_flag(flag):
		return
	var enemy = map.active.actors[flag]
	# Approach before the first tell so neutral braking is not part of a dodge.
	var gap := 475.0 if enemy.reach > 300 else 204.0
	await coast(enemy.position.x - gap * side)
	if failed:
		return
	if not await trip._skirmish(str(map.active.name) + "/" + flag):
		_fail("lost to " + flag)


func take_thermal() -> void:
	if failed: return
	await _approach(map.active.route.sections[4].landing)
	if not failed and not GameManager.has_story_flag("mail_lifted_wind_fir"):
		_fail("missed the mail above the rising air")


func pine() -> void:
	if complete:
		await rail_letter()
	else:
		await door("post_yard")
	if complete:
		await use("post_sled_away", false)
		# Take the low barrier at speed. The far end must stay latched,
		# and the runner must be able to return to the mill from behind.
		await trip._carry(KEY_D, int(map.active.gates.timber_cut.position.x) - 145)
		await trip._hop(KEY_D, 28)
		await door("post_incline", false)
	await door("timber_cut")
	if complete:
		await door("pine_cellar")
		await use("ash_sleeping")
		await cedar_wax()
		await door("timber_cut")
	await door("turn_basin")
	if complete:
		await sawmill()
	await door("sled_shop")
	await guard("post_courier_relief", -1)
	await use("post_sled_runner")
	await door("post_yard")
	await use("post_sled_away")
	await door("post_incline")
	if complete:
		await use("post_winch_live")
		await door("saw_apron")
		await door("wind_fir")
		await door("forage")
		await use("undelivered_mail")
		if not failed: await coast(map.active.route.pouch.x)
	else:
		await door("forage")
	await door("wind_fir")
	if complete: await take_thermal()
	await door("white_mail")
	if complete: await night_baton()
	await coast(map.active.route.width - 265)
	if complete and not failed:
		for leg in preload("res://scripts/patrol/MailRelay.gd").LEGS:
			if not GameManager.has_story_flag("mail_sent_" + leg): _fail("missed mail: " + leg)


func _chime(room: String, answer: String) -> void:
	if failed:
		return
	var flag := "twin_" + room
	var box = map.active.marks[flag]
	await use(flag, false)
	for note in answer:
		if failed: return
		await coast(box.position.x + box.SPAN * (-1 if note == "大" else 1))
		await trip._tap(KEY_F)
	await use(flag)


func sawmill() -> void:
	await door("saw_cradle")
	await use("wood_index")
	await door("lantern_crane")
	await use("purse_lantern_crane")
	await door("kerf")
	await door("saw_bridge")
	await use("purse_saw_bridge")
	await use("post_winch_gear")
	await door("resin_stacks")
	await door("lantern_room")
	await _chime("lantern_room", "大小大")
	await use("coal_names")
	await door("resin_stacks")
	await door("saw_cradle")
	await door("turn_basin")


func rime() -> void:
	if GameManager.player_hp * 3 <= GameManager.player_max_hp:
		await use("flume_spare")
	if complete: await blue_harbour()
	await door("horsehead")
	if complete:
		await use("rime_raised", false)
	await door("shingle")
	if complete: await rill_race()
	if complete:
		await use("level_nick")
	await door("flood_lamp")
	if complete:
		await door("lamp_well")
		await _chime("lamp_well", "小大大")
		await use("lamp_glove")
		await door("flood_lamp")
	await door("standpipe")
	await guard("rime_pipe_watch", -1)
	await use("rime_gauge")
	await door("head_gate")
	await use("rime_inlet")
	await door("wheel_loft")
	await use("rime_raised")
	if complete:
		await door("horsehead")
		await door("wheel_loft")
	await door("spill_ice")
	await door("rime_flume")
	await door("vent_gorge")
	await door("loop_pool")
	await use("rime_balanced")
	await door("silt_mouth")
	if complete: await tidal_clock()
	await coast(map.active.route.width - 265)


func _abbey_runout(target: String) -> void:
	if failed: return
	var gate = map.active.gates[target]
	await coast(gate.position.x - 610.0)
	if failed: return
	trip._hold([KEY_D])
	await trip._frames(195)
	trip._hold([])
	if InteractionFocus.focused != gate or absf(p.position.x - gate.position.x) >= 70:
		_fail("skied past " + target)


func abbey(miss_vane := false) -> void:
	if complete: await twin_vanes()
	if not complete: await _abbey_runout("weather_tower")
	await door("weather_tower")
	if complete:
		await use("abbey_veered", false)
	else:
		await _abbey_runout("lee_breach")
	await door("lee_breach")
	if complete:
		await use("tattered_sleeve")
		await woven_shelter()
	else:
		await _abbey_runout("slack_hall")
		await door("slack_hall")
	if complete:
		await door("fold_closet")
		await _chime("fold_closet", "大大小小")
		await use("inverted_sails")
		await door("blue_transom")
		await _chime("blue_transom", "小大小大")
		await use("abbey_prism")
		await door("slack_hall")
	await door("wind_vane_room")
	await guard("vane_sentinel")
	if not miss_vane: await use("abbey_vane")
	await door("canvas_gully")
	# The long optional roof circuit has three more patrols. Stop at the
	# sailmaker's first-aid kit when wounded on the way to the high wind.
	if not failed and GameManager.player_hp * 4 < GameManager.player_max_hp * 3:
		await use("sail_tin")
	await door("window_return")
	await door("sail_spindle")
	if miss_vane:
		await use("wind_pivot_free", false)
		await door("wind_vane_room")
		await use("abbey_vane")
		await door("sail_spindle")
	await use("wind_pivot_free")
	await door("wind_clutch")
	await use("abbey_veered")
	if complete:
		await door("weather_tower")
		await door("wind_clutch")
	await door("storm_walk")
	await door("singing_roof")
	await use("wake_bell_moving")
	await door("wake_arch")
	if complete: await rescue_kite()
	await coast(map.active.route.width - 265)


func fault() -> void:
	if complete:
		await organ_stop()
	else:
		await door("empty_cage")
	if complete:
		await use("fault_reversed", false)
	await door("east_bearings")
	var lens := GameManager.has_story_flag("abbey_prism")
	await use("prism_throws", lens)
	if lens:
		await door("lost_headroom")
		await door("tooth_cut")
		if complete:
			await door("hearth_bend")
			await use("handed_notes")
			await door("tooth_cut")
	else:
		await door("hearth_bend")
		if complete:
			await use("handed_notes")
		await door("tooth_cut")
	if complete:
		await ore_shift()
	else:
		await door("ladle_yard")
	if not failed and not GameManager.has_story_flag("ladle_master"):
		await guard("ladle_master", -1 if p.position.x > map.active.actors.ladle_master.position.x else 1)
	await use("chime_tongue")
	await door("gear_fall")
	await door("clockwell")
	await use("foundry_test_note")
	await door("chain_drum")
	await use("fault_reversed")
	if complete:
		await door("empty_cage")
		await _ride_chain()
		await door("chain_drum")
	await door("undertone")
	await door("strike_walk")
	await door("upstroke")
	if complete: await bronze_eclipse()
	await door("drawbar")
	if complete:
		await door("hammer_crypt")
		await _chime("hammer_crypt", "大大小大")
		await use("forge_witness")
		await door("drawbar")
	await coast(map.active.route.width - 265)


func lune() -> void:
	if complete: await waxing_dial()
	await door("ring_seat")
	if complete:
		await use("lunar_drive", false)
	await door("blue_ladder")
	var upper := complete and not OS.get_cmdline_user_args().has("low-road")
	if upper:
		await use("summit_post_wind")
		if not failed:
			await _approach(map.active.route.sections[1].landing)
		if not failed:
			var bridge: PackedVector2Array = map.active.route.sections[2].bridge
			await coast(bridge[2].x - 460.0)
			trip._hold([KEY_D])
			for i in 100:
				if p.position.x > bridge[2].x - 72: break
				await trip._frames(1)
			await trip._hop(KEY_D, 32)
			await coast(bridge[4].x)
			if p.position.y > map.active.route.origin.y + bridge[4].y:
				_fail("missed the upper post road")
			await rest_if_wounded("summit_post_tin")
	await door("meridian")
	if complete:
		await use("two_poles")
	await door("pale_caldera")
	if complete: await old_summit()
	await door("last_orbit")
	await guard("orbit_watcher")
	await use("moon_vernier")
	await door("dawn_scope")
	if complete or GameManager.player_hp <= 46:
		await rest_if_wounded("halo_tin")
	if complete:
		await door("shadow_box")
		await _chime("shadow_box", "小大小小大")
		await door("moon_eye")
		await _chime("moon_eye", "大大小小大大")
		await use("plate_lune")
		await door("dawn_scope")
	await door("shadow_cup")
	await door("brass_ridge")
	if upper:
		await use("summit_ore_clock")
		await _ride_chain()
		if not failed:
			var bridge: PackedVector2Array = map.active.route.sections[3].bridge
			await coast(bridge[2].x)
			if p.position.y > map.active.route.origin.y + bridge[2].y:
				_fail("lost the brass ridge landing")
	await door("east_eye")
	if complete: await earthshine()
	await use("focus_halo")
	await door("axle_ledge")
	await use("lunar_drive")
	if complete:
		await door("ring_seat")
		if not failed: await _approach(map.active.route.sections[1].landing)
		await _ride_rim()
		await door("axle_ledge")
	await door("crossbeam")
	if complete:
		await use("star_station")
	await door("wane_dock")
	await use("moon_descender")
	await coast(map.active.route.width - 265)


func _ride_chain() -> void:
	if failed:
		return
	var car = map.active.get_node("Counterweight")
	await coast(car.global_position.x)
	if failed:
		return
	trip._hold([KEY_S])
	var berth: Vector2 = car.survey_track()[-1]
	for tick in 410:
		await trip._frames(1)
		if car.global_position.distance_to(berth) > 0.25:
			continue
		if absf(p.global_position.x - berth.x) < 95 and p.is_on_floor():
			return
		break
	_fail("missed the return chain")


func _ride_rim() -> void:
	if failed:
		return
	var rim = map.active.get_node("MoonRim")
	var health: int = GameManager.player_hp
	for flag in rim.flags:
		trip._hold([KEY_D])
		for tick in 1100:
			if p.position.x >= flag.global_position.x:
				break
			await trip._frames(1)
		if not p.is_on_floor() or absf(p.position.x - flag.global_position.x) > 20:
			_fail("not on the lip at " + str(flag.position))
			return
		await trip._hop(KEY_D, 30)
	var plume: Vector2 = map.active.route.sections[4].lower
	await coast(plume.x)
	if rim.phrase != 5 or GameManager.player_hp < health:
		_fail("missed a moon shelf: " + str(rim.phrase))


func check_tow(key: String) -> void:
	if failed: return
	var car = map.active.get_node_or_null("Tow"+key)
	if not is_instance_valid(car) or car.rider!=p: _fail("missing freight "+key)

func rest_if_wounded(key: String) -> void:
	if not failed and GameManager.player_hp*2 < GameManager.player_max_hp and not GameManager.has_story_flag(key):
		await use(key)

func signal_pass(key: String) -> void:
	if failed or GameManager.has_story_flag(key): return
	var segment: Dictionary = {}
	for section in map.active.route.sections:
		if section.get("signal","")==key: segment=section
	if segment.is_empty():
		_fail("missing signal "+key)
		return
	var end: float = segment.start+segment.length
	await coast(end-50)
	for lap in 2:
		if GameManager.has_story_flag(key): return
		await coast(segment.start+45)
		if GameManager.has_story_flag(key): return
		await coast(end-50)
	if not GameManager.has_story_flag(key): _fail("missed gates "+key)

func rail_letter() -> void:
	await door("siding")
	await door("red_intake")
	await door("mail_pit")
	await use("purse_mail_pit")
	await use("take_canvas")
	await check_tow("take_canvas")
	await door("red_intake")
	await check_tow("take_canvas")
	await door("bore_round")
	await use("purse_bore_round")
	await door("lamp_oil")
	await use("lamp_fed")
	await door("steam_house")
	await guard("kiln_bell_quiet")
	await use("cancelled_mail")
	await door("stamp_sort")
	await door("rope_floor")
	await use("brass_cord")
	await door("red_platform")
	await use("rail_letter")
	await door("post_yard")

func cedar_wax() -> void:
	await door("sap_kiln")
	await door("amber_west")
	await use("north_resin")
	await door("blue_pith")
	await use("heart_oil")
	await use("purse_blue_pith")
	await door("spout_run")
	await door("steamer")
	await use("tank_switch")
	await door("pink_pitch")
	await door("sun_tree")
	await use("sun_tree_tap")
	await use("purse_sun_tree")
	await door("turn_apron")
	await door("long_wick")
	await use("purse_long_wick")
	await use("winter_wax")
	await use("cedar_wax")
	await door("lantern_pitch")

func night_baton() -> void:
	await door("night_green")
	await signal_pass("race_start")
	await door("lantern_mile")
	await signal_pass("race_coast")
	await door("thin_span")
	await signal_pass("race_wide")
	await door("reed_house")
	await signal_pass("race_bells")
	await use("night_relay")
	await door("frost_hand")
	await signal_pass("race_turn")
	await door("bell_cap")
	await use("purse_bell_cap")
	await use("bell_twine")
	await door("lantern_tarn")
	await signal_pass("race_water")
	await door("short_rise")
	await signal_pass("race_end")
	await door("racer_gate")
	await use("night_baton")
	await door("white_mail")

func blue_harbour() -> void:
	await door("narrows")
	await door("watch_jetty")
	await use("floating_lever")
	await door("skiff_hold")
	await _chime("skiff_hold", "小小大")
	await use("lost_buoy")
	await door("watch_jetty")
	await check_tow("lost_buoy")
	await door("boot_point")
	await use("purse_boot_point")
	await door("moor_line")
	await use("purse_moor_line")
	await door("signal_hill")
	await use("coals_glow")
	await use("lighthouse_sees")
	await door("ice_pilot")
	await signal_pass("pilot_bells")
	await use("pilot_signal")
	await door("fog_hat")
	await guard("fog_hat_clear")
	await use("cove_warm")
	await door("life_station")
	await use("blue_harbour")
	await door("rime_tail")

func rill_race() -> void:
	await door("sluice_house")
	await door("head_pool")
	await use("purse_head_pool")
	await door("reflected_dam")
	await use("upper_weir")
	await door("tube_neck")
	await use("purse_tube_neck")
	await door("blue_pump")
	await use("deep_pump")
	await use("pump_float")
	await door("spring_sill")
	await door("red_pool")
	await use("purse_red_pool")
	await use("red_pigment")
	await door("hollow_aqueduct")
	await door("press_gate")
	await use("check_valve")
	await use("rill_race")
	await door("red_flume")
	await door("shingle")

func tidal_clock() -> void:
	await door("hour_house")
	await use("tidal_clock", false)
	await door("low_tide")
	await door("pendulum")
	await signal_pass("open_hour")
	await door("amber_watch")
	await use("fast_catch")
	await use("purse_amber_watch")
	await door("clock_cut")
	await use("purse_clock_cut")
	await door("colour_pass")
	await door("ebb_chime")
	await signal_pass("first_wave")
	await signal_pass("last_wave")
	await door("slack_tide")
	await use("slow_catch")
	await door("high_tide")
	await use("purse_high_tide")
	await door("tide_face")
	await use("clock_hour")
	await door("hour_house")
	await use("tidal_clock")
	await door("silt_mouth")

func twin_vanes() -> void:
	await door("wind_mill")
	await use("twin_vanes", false)
	await door("west_tooth")
	await door("spire_knot")
	await use("purse_spire_knot")
	await door("cloud_spokes")
	await use("west_wheel")
	await door("lee_quarry")
	await use("purse_lee_quarry")
	await door("wind_mill")
	await door("boreal_porch")
	await door("weather_cock")
	await use("brass_joint")
	await _chime("weather_cock", "大小小大")
	await door("sail_cloister")
	await guard("cloister_sail_furled")
	await door("east_cloth")
	await use("east_wheel")
	await door("wind_mill")
	await use("twin_vanes")
	await door("nunatak")

func woven_shelter() -> void:
	await door("dyer_hall")
	await use("red_bobbin")
	await door("red_card")
	await door("spun_walk")
	await use("purse_spun_walk")
	await door("shuttle_hull")
	await use("ash_shuttle")
	await door("spare_bed")
	await use("purse_spare_bed")
	await use("spare_lining")
	await door("fray_cliff")
	await door("bright_loom")
	if GameManager.player_hp < GameManager.player_max_hp:
		await use("weaver_tin")
	await use("ready_loom")
	await door("fray_cliff")
	await signal_pass("braid_weft")
	await door("knot_row")
	await use("purse_knot_row")
	await use("strung_warp")
	await door("camp_cloth")
	if not failed and map.active.gates.slack_hall.visible:
		_fail("open sail before stretching the cloth")
	await use("woven_shelter")
	await door("slack_hall")

func rescue_kite() -> void:
	await door("kite_yard")
	await door("lost_train")
	await use("purse_lost_train")
	await door("folded_wing")
	await use("swallow_haul")
	await use("purse_folded_wing")
	await door("reel_cave")
	await check_tow("swallow_haul")
	await use("cotton_reel")
	await door("feather_gap")
	await door("shrine_drum")
	await signal_pass("sound_for_help")
	await door("sky_stair")
	await use("cut_frost")
	await door("tie_light")
	await use("light_for_help")
	await door("search_party")
	await use("purse_search_party")
	await door("paper_wing")
	await check_tow("swallow_haul")
	await signal_pass("gather_wind")
	await use("rescue_kite")
	await door("kite_run")
	await door("wake_arch")

func organ_stop() -> void:
	await door("organ_loft")
	await use("organ_stop", false)
	await door("market_echo")
	await use("purse_market_echo")
	await door("bass_court")
	await signal_pass("bronze_one")
	await door("stop_box")
	await use("purse_stop_box")
	await use("reed_stopper")
	await _chime("stop_box", "小小大大小")
	await door("bass_court")
	await signal_pass("bronze_two")
	await door("prayer_reed")
	await signal_pass("bronze_three")
	await door("bent_pipe")
	await use("purse_bent_pipe")
	await door("air_strut")
	await door("high_court")
	await signal_pass("bronze_four")
	await use("whistle_free")
	await door("diapason")
	await signal_pass("organ_air")
	await door("organ_loft")
	await use("organ_stop")
	await door("empty_cage")

func ore_shift() -> void:
	await door("sorting_gate")
	await use("cart_chain")
	await door("spare_axle")
	await use("purse_spare_axle")
	await check_tow("cart_chain")
	await door("heel_brake")
	await use("weight_in")
	await door("cup_ring")
	await signal_pass("cup_motion")
	await door("heart_rail")
	await use("foundry_stamp")
	await use("purse_heart_rail")
	await door("blue_log")
	await use("ore_tally")
	await _chime("blue_log", "小大大小")
	await door("sling_room")
	await use("purse_sling_room")
	await door("bone_scale")
	await guard("bone_scale_still")
	await check_tow("cart_chain")
	await use("weight_out")
	await door("last_cart")
	await use("ore_shift")
	await door("hollow_rail")
	if OS.get_cmdline_user_args().has("low-road"):
		await door("tooth_cut")
		await door("ladle_yard")
		return
	await door("ladle_yard")
	if not failed and (map.active.gates.hollow_rail.locked() or not map.active.gates.hollow_rail.visible):
		_fail("cage did not unlatch on arrival")

func bronze_eclipse() -> void:
	await door("casting_sun")
	await door("west_heat")
	await use("purse_west_heat")
	await door("ore_petal")
	await use("sun_brace")
	await door("iris_slit")
	await _chime("iris_slit", "大小小大小")
	await use("sun_seed")
	await use("purse_iris_slit")
	await door("vesper_dam")
	await door("bell_water")
	await signal_pass("water_echo")
	if not failed and map.active.actors.rain_watch.state != 0: _fail("awoke the listener")
	await door("flame_basin")
	await use("molten_gold")
	await door("sun_tapper")
	await signal_pass("sun_rings")
	await use("sun_knocker")
	await door("eclipse_room")
	await use("iris_set")
	await door("melt_nave")
	await use("bronze_eclipse")
	await door("casting_sun")
	await door("upstroke")

func waxing_dial() -> void:
	await door("star_lobby")
	await use("gather_brass")
	await door("mercury_bowl")
	await use("purse_mercury_bowl")
	await door("broken_eye")
	await use("night_lens")
	await _chime("broken_eye", "大小大小大")
	await door("sidereal_stair")
	await use("purse_sidereal_stair")
	await door("morning_glass")
	await use("dawn_light")
	await door("two_meridians")
	await door("evening_glass")
	await guard("dusk_glass_clear")
	await use("dusk_light")
	await door("tilt_yard")
	await signal_pass("starlight")
	await door("pale_scale")
	await use("waxing_dial")
	await door("eastern_halo")

func old_summit() -> void:
	await door("moss_gate")
	await door("flag_base")
	await vault("rise_one")
	await door("red_angle")
	await door("fire_slope")
	await signal_pass("cross_slope")
	await door("long_gaze")
	await use("purse_long_gaze")
	await use("petal")
	await door("blue_rise")
	await vault("rise_two")
	await door("split_bark")
	await use("purse_split_bark")
	await door("last_banner")
	await vault("rise_three")
	await door("old_mark")
	await use("old_summit")
	await door("flag_fall")
	await door("pale_caldera")

func vault(key: String) -> void:
	if failed or GameManager.has_story_flag(key): return
	var rim:=PackedVector2Array()
	for s in map.active.route.sections:
		if s.get("leap","")==key: rim=s.bridge
	if rim.is_empty():
		_fail("no pennants "+key)
		return
	await coast(rim[0].x+36)
	if failed: return
	await trip._hop(KEY_D,25)
	trip._hold([KEY_D])
	for k in 480:
		if p.position.x>rim[2].x-45: break
		await trip._frames(1)
	print("TAKEOFF ",key," ",p.position-map.active.route.origin," goal ",rim[2]," speed ",p.velocity)
	await trip._hop(KEY_D,34)
	await coast(rim[4].x)
	if not GameManager.has_story_flag(key): _fail("missed jump "+key)

func earthshine() -> void:
	await door("return_glow")
	await _chime("return_glow", "小大大小大小")
	await use("moon_dust")
	await door("copper_arc")
	await door("silver_claw")
	await use("purse_silver_claw")
	await door("rim_light")
	await vault("night_vault")
	await door("lens_cell")
	await use("polar_film")
	await use("purse_lens_cell")
	await door("white_bow")
	await use("purse_white_bow")
	await use("sky_east")
	await door("snow_glass")
	await use("sky_west")
	await door("crossing_ears")
	await use("purse_crossing_ears")
	await vault("night_arc")
	await signal_pass("night_lap")
	await door("earthrise")
	await use("earthshine")
	await door("drift_quiet")
	await door("return_glow")
	await door("east_eye")
