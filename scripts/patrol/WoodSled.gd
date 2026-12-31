extends "res://scripts/systems/InteractionTarget.gd"

# The loaded sled stays on the low road. The chimney under the last step
# only catches a deliberate jump, so a through skier keeps both routes.
const Land := preload("res://scripts/patrol/Relief.gd")
const Wood := preload("res://scripts/patrol/Timber.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const LOAD := 16850.0
const STACKED := "timber_firewood"
const WARMED := "timber_hearth"
const PURSE := 10

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _hearth: Vector2
var _dock: Vector2
var _runner: Sprite2D
var _bundle: Sprite2D
var _bowl: Sprite2D
var _shoved := false
var _speed := 0.0
var _cellar := false
var _lit := false
var _toasting := false


static func lay(room: Dictionary) -> void:
	if room.id != "timber_cut":
		return
	var ledge: PackedVector2Array = room.sections[5].landing_deck.surface
	var vent := Land.foot(ledge, ledge[-1].x - 63)
	room.drafts.append([Land.foot(room.ground, vent.x), vent + Vector2.DOWN * 76, STACKED])


static func dress(wing) -> void:
	var cellar: bool = wing.route.id == "pine_cellar"
	if cellar:
		if not GameManager.has_story_flag(STACKED):
			return
	elif wing.route.id != "timber_cut":
		return
	var sled := new()
	sled.name = "WoodSled"
	sled._rider = wing.rider
	sled._bed = wing.ground
	sled._cellar = cellar
	wing.add_child(sled)


func _init() -> void:
	var label := Label.new()
	label.name = "PromptLabel"
	label.text = "推柴橇"
	add_child(label)
	collision_layer = 0
	collision_mask = 0
	z_index = -1


func _ready() -> void:
	var wing := get_parent()
	if _cellar:
		var note: Vector2 = wing.marks.ash_sleeping.data.place
		var shelf: PackedVector2Array = wing._support(note)
		position = Land.foot(shelf, note.x - 76)
		Wood.plant(wing, Wood.LOG, Land.foot(shelf, note.x + 80), 40, -2)
		_lit = GameManager.has_story_flag("winter_wax")
		set_physics_process(_lit)
		return
	var ledge: PackedVector2Array = wing.route.sections[5].landing_deck.surface
	_dock = Land.foot(_bed, ledge[0].x + 46)
	_hearth = Land.foot(ledge, _dock.x + 164)
	_bowl = Goods.at(wing, Goods.FIRE, _hearth, 84, -2)
	var axle := Land.foot(ledge, _dock.x) + Vector2.UP * 22
	var rope := Line2D.new()
	rope.points = PackedVector2Array([axle, _dock + Vector2.UP * 28])
	rope.default_color = Color("#6b4234")
	rope.width = 3.0
	rope.z_index = -2
	wing.add_child(rope)
	Goods.at(wing, Goods.GEAR, axle + Vector2.DOWN * 22, 48, -1)
	_runner = Wood.plant(wing, Wood.SLED, _dock, 54, -1)
	_bundle = Wood.plant(wing, Wood.LOG, Vector2.ZERO, 44, -1)
	if GameManager.has_story_flag(STACKED):
		_slide(_dock.x)
		_light()
	else:
		Goods.Brazier.light(_bowl, false)
		_slide(LOAD)
		set_physics_process(false)


func can_focus() -> bool:
	if _cellar or _lit or _speed > 80 or not is_instance_valid(_rider) \
			or not _rider.is_on_floor() or _rider.is_traversing_depth():
		return false
	return within_reach(_rider, 95)


func use_focused() -> void:
	if not can_focus():
		return
	if not _shoved:
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		if hud:
			hud.show_echo("跟上去，帮柴橇越过坡顶。")
	_shoved = true
	_speed = 530
	prompt_label.text = "再推一把"
	SoundManager.play_clasp()
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() or _rider.aboard_balloon:
		return
	var boots := to_local(_rider.global_position) + Vector2.DOWN * 24
	var level := _rider.is_on_floor() and absf(boots.y) < 36
	if _lit:
		var near := level and absf(boots.x) < 82
		if near and not _toasting:
			_rider.warm_runners()
			if not _cellar and not GameManager.has_story_flag(WARMED):
				GameManager.set_story_flag(WARMED)
				GameManager.award_keeper_gold(PURSE, self, global_position + Vector2.UP * 76)
				SaveSystem.save()
		_toasting = near
		return
	# Uphill the teeth hold a stopped sled. Meet it on skis, strike
	# the rear binding or walk back to it and give it another push.
	if boots.x < 0 and boots.x > -100 and Blade.cut_reaches(_rider, global_position + Vector2(-27,-30)):
		if _speed < 670:
			_speed = 780
			SoundManager.play_clasp()
	elif level and boots.x >= -82 and boots.x <= 0 and _rider.velocity.x > 65:
		_speed = maxf(_speed, _rider.velocity.x + 74)
	if _speed <= 0:
		return
	_speed = maxf(0.0, _speed + (620 * sin(_runner.rotation) - 125) * dt)
	_slide(minf(_dock.x, position.x + _speed * dt))
	if position.x >= _dock.x:
		GameManager.set_story_flag(STACKED)
		SoundManager.play_home_bell(true)
		SaveSystem.save()
		_light(true)


func _slide(x: float) -> void:
	position = Land.foot(_bed, x)
	_runner.position = position
	_runner.rotation = (Land.foot(_bed, x + 37) - Land.foot(_bed, x - 37)).angle()
	_bundle.position = position + Vector2.UP.rotated(_runner.rotation) * 26
	_bundle.rotation = _runner.rotation


func _light(hoist := false) -> void:
	_lit = true
	position = _hearth
	Goods.Brazier.light(_bowl, true)
	Lamp.spill(self, Vector2.UP * 42, Vector2(285,221), Lamp.AMBER, 0.84)
	var stack := _hearth + Vector2(-86, 1)
	_speed = 0.0
	_bundle.rotation = 0
	if hoist:
		var lift := create_tween().set_trans(Tween.TRANS_SINE)
		lift.tween_property(_bundle, "position", Vector2(_dock.x, stack.y - 19), 0.7)
		lift.tween_property(_bundle, "position", stack, 0.25)
	else:
		_bundle.position = stack
