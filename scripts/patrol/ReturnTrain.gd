extends "res://scripts/systems/InteractionTarget.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Platform := preload("res://scripts/patrol/ReturnPlatform.gd")
const Coach := preload("res://scripts/patrol/ReturnCoach.gd")
const Express := preload("res://scripts/patrol/MailTrain.gd")
const FARE := 6
# One snow bench along each excursion, off the timed signals, patrols and
# free links. The sidings don't create chart exits or change any door.
const SIDINGS := {
	"red_intake": 1460, "steamer": 4460, "lantern_tarn": 7860,
	"signal_hill": 7960, "blue_pump": 14000, "colour_pass": 18220,
	"wind_mill": 11960, "spun_walk": 10360, "reel_cave": 7540,
	"high_court": 18180, "heart_rail": 12540, "ore_petal": 3540,
	"morning_glass": 4260, "split_bark": 5600, "white_bow": 6860,
}

var _wing: Node2D
var _rider: CharacterBody2D
var _coach: Coach
var _home: Dictionary
var _quoted := false


static func plan(book) -> void:
	var home: Dictionary = book.routes[book.first]
	home.return_train = Land.foot(home.ground, 640.0)
	for id in SIDINGS:
		if book.routes.has(id):
			var road: Dictionary = book.routes[id]
			road.return_train = Land.foot(road.ground, SIDINGS[id])


static func dress(wing: Node2D) -> void:
	var road: Dictionary = wing.route
	if not road.has("return_train"):
		return
	var terminal: bool = road.id == wing.book.first
	var platform := Platform.new()
	platform.install(wing, road.return_train, terminal)
	if terminal:
		return
	var stop := new()
	stop.name = "ReturnTrain"
	stop.position = road.return_train
	stop._wing = wing
	stop._rider = wing.rider
	stop._home = wing.book.routes[wing.book.first]
	stop._coach = Coach.new()
	platform.add_child(stop._coach)
	var hint := Label.new()
	hint.name = "PromptLabel"
	stop.add_child(hint)
	stop.collision_layer = 0
	stop.collision_mask = 0
	stop.monitoring = false
	stop.monitorable = false
	wing.add_child(stop)


func _ready() -> void:
	KeybindManager.prompt_changed.connect(_caption)
	_quote(false)


func can_focus() -> bool:
	return is_instance_valid(_rider) and _rider.is_on_floor() and not _rider.is_traversing_depth() \
		and not _rider._is_dead and not _rider.aboard_balloon and absf(_rider.velocity.x) < 120 \
		and within_reach(_rider, 103.0)


static func price() -> int:
	return maxi(0, FARE - Express.rebate())


func _unavailable() -> String:
	# This is an early way out, not an award. A discovered room alone
	# does not prove a visit to the first platform.
	var scene: String = _wing.world.scene_file_path
	if not GameManager.chart_has_room(scene, _home.id) \
			or not GameManager.chart_shows(scene, _home.id, _home.origin + _home.return_train):
		return "尚未到过起点站"
	var cost := price()
	if GameManager.gold < cost:
		return "还差 %d 金" % (cost - GameManager.gold)
	return ""


func use_focused() -> void:
	if not can_focus() or get_tree().paused or SceneManager.is_world_input_blocked():
		return
	var blocked := _unavailable()
	if not blocked.is_empty():
		_quote(false)
		InteractionFocus.observe(self, blocked)
		return
	if not _quoted:
		_quote(true)
		return
	_quote(false)
	var target: Vector2 = _home.origin + _home.return_train + Vector2.UP * 26.5
	_coach.fare = price()
	_rider.enter_depth_passage(global_position, target, _coach)


func _quote(open: bool) -> void:
	_quoted = open
	set_process_input(open)
	set_physics_process(open)
	_caption()


func _caption() -> void:
	var cost := price()
	var fare := "免票" if cost == 0 else "%d 金" % cost
	if _quoted:
		prompt_label.text = "回%s · %s　%s 取消" % [_home.name, fare, KeybindManager.get_prompt_text("ui_cancel")]
	else:
		prompt_label.text = "返程列车 · " + fare


func _physics_process(_dt: float) -> void:
	if not can_focus() or InteractionFocus.focused != self or SceneManager.is_world_input_blocked():
		_quote(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _quoted:
		_quote(false)


func _input(event: InputEvent) -> void:
	# Only capture cancel. InteractionFocus owns both presses, even on
	# a remapped pad; the usual menu accept button also jumps in the field.
	if _quoted and event.is_action_pressed("ui_cancel") and KeybindManager.fresh_press(event):
		_quote(false)
		get_viewport().set_input_as_handled()
