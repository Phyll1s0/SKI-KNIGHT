extends Node2D

# Returning with water changes the same ice bridge. The letter, rescued
# trout or float make the first leap generous. Crossing the gap and riding
# the other bank to its pressure wheel can operate the actual lower gate.
const Land := preload("res://scripts/patrol/Relief.gd")
const School := preload("res://scripts/patrol/CharRun.gd")
const Fish := preload("res://scripts/effects/ArcticChar.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Valve := preload("res://scripts/patrol/RimeValve.gd")
const Mail := preload("res://scripts/patrol/FirstDelivery.gd")
const Jet := preload("res://scripts/patrol/SpringJet.gd")
const Pull := preload("res://scripts/patrol/ValvePull.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const WHEEL := 7476.0
const RING := 8650.0
const RUN := 9520.0
const CUT := "挥剑放水，向左压闸"
const LIFT := "跟金鳟向左跳"
const STRIKE := "挥剑转动压轮"
const DRIVE := "rime_raised"
var _body: CharacterBody2D
var _takeoff: PackedVector2Array
var _landing: PackedVector2Array
var _float: Sprite2D
var _wheel: Sprite2D
var _ring: Vector2
var _stop: Vector2
var _leader := Fish.new()
var _last := Vector2.INF
var _age := 0.0
var _call := false
var _surf := false
var _opened := false
var _fed := false
var _flow := 0.0
var _spray := 0.0
var _wash := ShaderMaterial.new()
var _sheet: ColorRect
var _leap := 0.0


static func carries_reply() -> bool:
	return GameManager.has_story_flag(Mail.REPLY) or GameManager.has_story_flag(School.Link.MARK) \
			or School.Gifts.active(School.Gifts.FLOAT_RING)


static func fit(side) -> void:
	if side.route.id != "horsehead": return
	var turn := new()
	turn.name = "SluiceReturn"
	turn._body = side.rider
	turn._landing = side.route.run.banks[0]
	turn._takeoff = side.route.run.banks[1]
	turn.process_physics_priority = side.rider.process_physics_priority + 2
	turn.z_index = -1
	side.add_child(turn)


func _ready() -> void:
	_ring = Land.foot(_takeoff, RING) + Vector2.UP * 36
	_stop = Land.foot(_landing, WHEEL)
	_fit_wash()
	_float = Goods.at(self, Goods.BUOY, _ring + Vector2.DOWN * 40, 81)
	var base := Sprite2D.new()
	Valve._piece(base, Valve.JUNCTION, Vector2(935, 592), 96)
	base.position = _stop + Vector2.DOWN * 5
	add_child(base)
	_wheel = Sprite2D.new()
	Valve._piece(_wheel, Valve.WHEEL, Vector2(310, 935), 64)
	_wheel.position = _stop + Vector2.UP * 48
	add_child(_wheel)
	_leader.golden = true
	_leader.scale.y = 1.22
	add_child(_leader)
	Jet.mount(self)
	Pull.mount(self)
	GameManager.story_flag_changed.connect(_check)
	_check("rime_inlet", true)


func _check(key: String, _done: bool) -> void:
	if key != "rime_inlet" and key != DRIVE: return
	visible = GameManager.has_story_flag("rime_inlet")
	_opened = GameManager.has_story_flag(DRIVE)
	$SpringJet.refresh(_opened)
	$ValvePull.stow(_opened)
	set_physics_process(visible)
	_float.modulate = Color("#a5c5df") if _opened else Color.WHITE
	_wheel.modulate = Color.WHITE if _opened else Color("#a0b2cf")
	if _opened or not visible:
		_fed = false
		_clear()
	_leader.hide()


# The lower handle stays available throughout. While already on a wave,
# the wheel is the next move. A skier below it can still choose either way.
func crossing(here: Vector2) -> Dictionary:
	if not visible or _opened: return {}
	var foot := to_local(here)
	if foot.x < WHEEL - 320 or foot.x > 10700: return {}
	var jet := $SpringJet as Jet
	var high := (foot.x <= _takeoff[-1].x and foot.x >= _takeoff[0].x \
			and foot.y <= Land.foot(_takeoff, foot.x).y + 12) or _leap > 0.0
	if _on(foot, _landing):
		if not _pressure():
			return {"at": to_global(_stop), "kind":"press", "title":"桥上压轮", "action":"attack",
					"tip":"没放水也能开闸。在桥上靠近轮子，挥剑转动压轮。"}
		var note := "沿冰桥向左滑过压轮。"
		if foot.x < WHEEL - 91: note = "压轮在右边，折回去滑过轮子。"
		return {"at": to_global(_stop), "kind":"press", "title":"桥上压轮", "action":"", "tip":note}
	if _surf or jet._riding:
		return {"at": to_global(_stop), "kind":"press", "title":"桥上压轮", "action":"",
				"tip":"乘水越过桥缝，向左滑过压轮。掉下去就沿地面向左，到分流闸压闸。"}
	if high and foot.x < _takeoff[0].x: return {}
	if high or (carries_reply() and foot.x > RUN - 232):
		var note := "向左滑，在浮圈旁挥剑，乘浪越过裂口压闸。"
		if foot.x < RING - 97:
			note = "往右回到浮圈边。挥剑后向左滑，乘浪越过裂口压闸。"
		if not high: note = "跟着金鳟向左跳。上桥后挥剑击中浮圈，乘浪压闸。"
		return {"at": _float.global_position, "kind":"buoy", "title":"冰桥浮圈",
				"action":"attack" if high else "jump", "tip":note, "aboard":high}
	var rope: Dictionary = $ValvePull.mark(foot)
	if not rope.is_empty(): return rope
	if jet._released:
		return {"at": to_global(jet._joint), "kind":"spring", "title":"回水管", "action":"jump",
				"tip":"在喷口向左跳，乘水柱上冰桥，滑过桥上的压轮。"}
	return {"at": jet.global_position, "kind":"ice_ring", "title":"冰封拉环", "action":"attack",
			"tip":"桥下挥剑破冰，在左边的水柱里向左跳。滑过桥上的轮子就能压闸。"}


func _on(foot: Vector2, bank: PackedVector2Array) -> bool:
	return _body.is_on_floor() and foot.x >= bank[0].x - 6 and foot.x <= bank[-1].x + 6 \
			and absf(foot.y - Land.foot(bank, foot.x).y) < 10


func _clear() -> void:
	_surf = false
	_call = false
	_flow = 0
	_spray = 0
	_leap = 0
	_sheet.hide()
	_leader.hide()
	queue_redraw()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_body): return
	var foot := to_local(_body.global_position) + Vector2.DOWN * 24
	var live: bool = _body.can_link_trail_action(_last, foot)
	_last = foot
	var intent := Input.get_axis("move_left", "move_right")
	$SpringJet.pass_under(foot, intent, live)
	$ValvePull.draw_out(foot, intent, live, dt)
	if not live or foot.x > 10620 or foot.x < 6640:
		if _call or _flow > 0 or _spray > 0 or _leap > 0 or _leader.visible: _clear()
		return
	_age = fposmod(_age + dt, TAU * 30)
	_wheel.rotation -= dt * (1.9 if _opened else _spray * 4.0)
	_leap = maxf(0, _leap - dt)
	if not _opened and carries_reply() and foot.x > 8780 and not _surf:
		_guide(foot, intent)
	else:
		_call = false
		_leader.hide()
	if not _opened:
		_burst(foot, intent, dt)
		if _on(foot, _landing):
			_roll(foot, intent)
	_spray = move_toward(_spray, 1.0 if _flow > 0 else 0.0, 4.0 * dt)
	_sheet.visible = _spray > 0.01
	if _sheet.visible:
		_wash.set_shader_parameter("phase", _age)
		_wash.set_shader_parameter("strength", _spray)
		_wash.set_shader_parameter("front", 1620.0 * (3.2 - _flow))
	queue_redraw()


func _guide(foot: Vector2, intent: float) -> void:
	var snow: Vector2 = Land.foot(get_parent().ground, foot.x)
	var near := foot.x >= RUN - 232 and foot.x <= RUN + 289 and intent < -0.1
	if _body.is_on_floor():
		_call = near and absf(snow.y - foot.y) < 8
		if _call:
			get_parent().world.lesson.fork(self, "jump", LIFT)
	elif _call:
		_call = false
		if _body.snow_takeoff and intent < -0.1 and not _body._brake_held:
			_body.launch_from_sling(Vector2(-clampf(-_body.velocity.x, 425, 545), -572))
			_body.trail_imprint.take_wind(_body)
			get_parent().world.lesson.learned(LIFT)
			_leap = 0.86
			SoundManager.play_landing_snow(0.77)
	_leader.visible = _leap > 0 or (intent < -0.1 and foot.x > RUN - 260 and foot.x < 10120)
	if _leader.visible:
		var p := clampf(1.0 - _leap / 0.86, 0.0, 1.0)
		var fish := snow + Vector2(-81, 24 + sin(_age * 7) * 15)
		if _leap > 0:
			fish = foot + Vector2(-65, 35 - sin(p * PI) * 56)
		_leader.swim(fish, -1, 15 * _age, -0.44 * cos(PI * p), 0.09)


func _burst(foot: Vector2, intent: float, dt: float) -> void:
	var on := _on(foot, _takeoff)
	var dx := foot.x - RING
	if _flow <= 0.0 and on:
		if dx > -90 and dx < 492:
			get_parent().world.lesson.fork(self, "attack", CUT)
		if Blade.cut_reaches(_body, to_global(_ring), Vector2(47, 28)):
			_fed = true
			_flow = 3.2
			get_parent().world.lesson.learned(CUT)
			SoundManager.play_ice_strike()
	if _flow <= 0.0: return
	_flow -= dt
	if _flow <= 0 or intent > 0.1 or foot.y > _stop.y + 57:
		_clear()
		return
	if _body._brake_held:
		_surf = false
		return
	if not _surf:
		if intent >= -0.1 or not on: return
		if foot.x > RING - 74:
			_body.velocity.x = minf(_body.velocity.x, -592.0)
			return
		_surf = true
		_body.launch_from_sling(Vector2(-726, -450))
		_body.trail_imprint.take_wind(_body)
		SoundManager.play_landing_snow(0.96)
	elif not _body.is_on_floor() and intent < -0.1:
		_body.velocity.x = minf(_body.velocity.x, -700)
	elif _on(foot, _landing):
		if intent < -0.1:
			_body.velocity.x = minf(_body.velocity.x, -636.0)
		elif absf(_body.velocity.x) < 8:
			_clear()


func _pressure() -> bool:
	return _fed or $SpringJet._released


func _roll(foot: Vector2, intent: float) -> void:
	# Either supply can drive this wheel. Braking ends the ride, but
	# does not shut the water off when the skier starts moving again.
	var dx := foot.x - WHEEL
	if _pressure():
		if absf(dx) < 92 and not _body._brake_held and absf(_body.velocity.x) > 15 \
				and (absf(intent) > 0.1 or _surf or $SpringJet._riding):
			_press(foot)
	elif dx > -235 and dx < 508:
		var lesson = get_parent().world.lesson
		if Blade.cut_reaches(_body, _wheel.global_position, Vector2(36, 33)):
			lesson.learned(STRIKE)
			SoundManager.play_ice_strike()
			_press(foot)
		else:
			lesson.fork(self, "attack", STRIKE)


func _press(foot: Vector2, rail: PackedVector2Array = _landing) -> void:
	var side := get_parent()
	var valve = side.marks[DRIVE]
	if valve.taken or not valve._fits(): return
	_surf = false
	_flow = 0
	GameManager.set_story_flag(DRIVE)
	valve.main.touch()
	_body.warm_runners()
	side.world.make_camp(to_global(Land.foot(rail, foot.x)) + Vector2.UP * 26)
	SaveSystem.save()
	var hud := side.world.get_node_or_null("HUD") as Node
	if hud: hud.show_echo("分流闸开了。沿左边下坡去量水环池。", "冰堰分流塔")


func _fit_wash() -> void:
	var lip := Land.foot(_takeoff, RING - 74)
	var land := Land.foot(_landing, RING - 754)
	var spray := ColorRect.new()
	spray.name = "Spill"
	spray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spray.position = Vector2(WHEEL - 54, lip.y - 173)
	spray.size = Vector2(RING - spray.position.x, 329)
	spray.z_index = -1
	_wash.shader = preload("res://scripts/effects/SluiceWave.gdshader")
	_wash.set_shader_parameter("span", spray.size)
	_wash.set_shader_parameter("drop", Vector2(land.y - lip.y, _stop.y - land.y))
	spray.material = _wash
	spray.hide()
	add_child(spray)
	_sheet = spray


func _draw() -> void:
	if not _surf or _spray < 0.12: return
	# A fan of droplets breaks from the actual trailing edges, even
	# during the leap and just before a rider turns off the wave.
	var boots := _last + Vector2.RIGHT * 16
	for i in 23:
		var t := fposmod(0.173 * i + _age * (2.0 + 0.37 * (i % 5)), 1.0)
		var p := boots + Vector2((54 + 79 * sin(4.1 * i)) * t + t * 84,
				-4.0 * (11 + (i * 13) % 31) * t * (1.0 - t) + 14.0 * t)
		Glow.glow(self, p, Vector2(6, 4), Color(0.84, 0.98, 1, (1.0 - t) * _spray))
		draw_circle(p, 0.9 + (i % 3) * 0.55, Color(0.86, 0.99, 1, 0.83 * (1.0 - t)))
