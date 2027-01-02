extends "res://scripts/systems/InteractionTarget.gd"

# A second approach to the same pressure wheel. The red ring hangs
# under the ice and the jet breaks through the joint between its banks.
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Spray := preload("res://scripts/effects/SpringWater.gd")
const OPEN := "rime_jet_released"
const SEAL := 8920.0
const CUT := "挥剑破冰，放出水柱"
const RISE := "在水柱里向左跳"
var _body: CharacterBody2D
var _wave: Node2D
var _snow: PackedVector2Array
var _joint: Vector2
var _hand: Vector2
var _frost := PackedVector2Array()
var _released := false
var _ready_to_jump := false
var _riding := false
var _water := Spray.new()


static func mount(wave) -> void:
	var jet := new()
	jet.name = "SpringJet"
	jet._wave = wave
	jet._body = wave._body
	jet._snow = wave.get_parent().ground
	jet.position = Land.foot(jet._snow, SEAL)
	var joint: Vector2 = wave._landing[-1].lerp(wave._takeoff[0], 0.5)
	jet._joint = Land.foot(jet._snow, joint.x)
	jet._hand = Land.foot(wave._takeoff, SEAL) + Vector2.DOWN * 76
	jet.collision_layer = 0
	jet.collision_mask = 0
	var label := Label.new()
	label.name = "PromptLabel"
	jet.add_child(label)
	wave.add_child(jet)
	jet.add_child(jet._water)
	var pipe := PackedVector2Array()
	for i in 7:
		var x := lerpf(SEAL + 6, joint.x, i / 6.0)
		pipe.append(Land.foot(jet._snow, x) - jet.position + Vector2.UP * 7)
	var crust := PackedVector2Array()
	for piece: Vector2 in [Vector2(0, 78), Vector2(32, 65), Vector2(61, 70), Vector2(95, 56), Vector2(119, 49)]:
		var knob := Land.foot(wave._takeoff, SEAL + piece.x) + Vector2.DOWN * piece.y
		jet._frost.append(knob)
		crust.append(knob - jet.position)
	jet._water.fit(jet._hand - jet.position, jet._joint - jet.position, jet._joint.y - joint.y, pipe, crust)
	jet._released = GameManager.has_story_flag(OPEN)


func refresh(opened: bool) -> void:
	_ready_to_jump = false
	_riding = false
	approach_name = "" if opened else ("回水管" if _released else "冰封拉环")
	prompt_label.text = "看" + approach_name
	_water.show_pressure(_released, opened)


func can_focus() -> bool:
	if approach_name.is_empty() or not is_instance_valid(_body) or not _body.is_on_floor():
		return false
	var foot := _body.global_position + Vector2.DOWN * 24 - global_position
	return absf(foot.y) < 54 and absf(foot.x) < 130 and within_reach(_body, 148)


func calls_ahead() -> bool:
	# Describe the stroke while moving. The explanation is for a skier
	# who comes to rest at the ring, not someone riding the bridge above.
	return false


func use_focused() -> void:
	if not can_focus(): return
	var start := "挥剑敲开拉环上的冰，左边的回水管就会喷水。"
	if _released: start = "水管已经通了，往左找桥缝下的水柱。"
	read_aloud(_body, approach_name, start + "\n在水柱里向左跳，滑过桥上的轮子就能压闸。")


func _struck() -> bool:
	for piece in _frost:
		if Blade.cut_reaches(_body, _wave.to_global(piece), Vector2(29, 35)):
			return true
	return false


func pass_under(foot: Vector2, intent: float, continuous: bool) -> void:
	if not continuous or foot.x > SEAL + 920 or foot.x < _wave.WHEEL - 135 or _wave._opened:
		_ready_to_jump = false
		_riding = false
		return
	var floor_y := Land.foot(_snow, foot.x).y
	var low := _body.is_on_floor() and absf(foot.y - floor_y) < 11
	var lesson = _wave.get_parent().world.lesson
	if not _released:
		if low and foot.x > SEAL and foot.x < SEAL + 518 and intent < -0.1:
			lesson.fork(self, "attack", CUT)
		if absf(foot.y - floor_y) < 84 and _struck():
			_released = true
			refresh(false)
			_water.shatter()
			GameManager.set_story_flag(OPEN)
			SoundManager.play_ice_crack()
			SaveSystem.save()
		return
	if _riding:
		if intent > 0.1 or _body._double_jump_used or _body._brake_held or foot.y > _joint.y + 36:
			_riding = false
		elif _body.is_on_floor():
			if not _wave._on(foot, _wave._landing):
				_riding = false
		else:
			_body.ease_descent(446)
		return
	var dx := foot.x - _joint.x
	if low:
		_ready_to_jump = dx >= -174 and dx < 436
		if dx > -155 and dx < 436 and intent < -0.1:
			lesson.fork(self, "jump", RISE)
	elif _ready_to_jump:
		# If the skier jumped a little early, the rising skis can still
		# meet the jet. Never scoop up a fall from the bridge.
		if (not _body.snow_takeoff and not _body._wind_foot.is_finite()) or intent >= -0.1 or _body._brake_held \
				or _body.velocity.y >= 0 or _body._double_jump_used or dx < -198:
			_ready_to_jump = false
		elif dx <= 145:
			_ready_to_jump = false
			_lift(foot)


func _lift(foot: Vector2) -> void:
	# Aim just uphill of the wheel. The player still has to land on
	# this bridge and ride across the rim to operate it.
	var landing := Land.foot(_wave._landing, _wave.WHEEL + 144)
	var g: float = _body.gravity
	var rise := sqrt(2.0 * g * (foot.y - landing.y + 106.0))
	var flight := (rise + sqrt(2.0 * g * 106.0)) / g
	_body.launch_from_sling(Vector2((landing.x - foot.x) / flight, -rise))
	_body.trail_imprint.take_wind(_body)
	_riding = true
	_water.kick()
	SoundManager.play_landing_snow(0.92)
