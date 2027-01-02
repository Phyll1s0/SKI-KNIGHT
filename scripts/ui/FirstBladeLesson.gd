extends "res://scripts/ui/TrailGesture.gd"

const BELL_CUTS := {"ring": "敲铃", "return": "击回", "riposte": "追斩"}

var foe: CharacterBody2D
var practice: Callable
var _braked := false
var _counter := false

func _ready() -> void:
	super._ready()
	_counter = foe.has_signal("counter_answered")
	if _counter:
		foe.counter_answered.connect(queue_free, CONNECT_ONE_SHOT)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(foe) or not is_instance_valid(rider) or foe._is_dead:
		queue_free()
		return
	if SceneManager.is_world_input_blocked() or rider._is_dead or not foe.is_visible_in_tree():
		_offer("")
	elif _counter:
		var opening: float = foe.counter_time_left()
		_offer("attack" if opening > 0.0 and rider.can_land_cut(foe, opening) else "")
	else:
		var cue: String = practice.call() if practice.is_valid() else ""
		_offer(_approach() if cue.is_empty() else cue)

func _refresh() -> void:
	if BELL_CUTS.has(_action):
		InteractionFocus.idle_caption = BELL_CUTS[_action]
		InteractionFocus.idle_keys = KeybindManager.get_prompt_text("attack")
	elif _action in ["spring_left", "spring_right"]:
		var side := "move_left" if _action == "spring_left" else "move_right"
		InteractionFocus.idle_caption = "借力跳"
		InteractionFocus.idle_keys = KeybindManager.get_prompt_text(side) + " + " + KeybindManager.get_prompt_text("jump")
	else:
		super._refresh()

func _approach() -> String:
	var gap := foe.global_position - rider.global_position
	if gap.x < 0.0 or foe.hp < foe.max_hp:
		queue_free()
		return ""
	if not rider.is_on_floor() or absf(gap.y) > 150.0 or gap.x > 540.0:
		return ""
	var speed := maxf(rider.velocity.x, 0.0)
	if Input.is_action_pressed("brake"):
		_braked = true
	# Leave time to see the key and come down to the soldier's speed.
	if not _braked and speed > 210.0 and gap.x <= 90.0 + speed * 0.65:
		# The camp descent and a short approach give the camera different
		# leads. Wait until the guard's weapon, not just its centre, fits.
		var screen := get_viewport().get_visible_rect()
		var guard := foe.get_global_transform_with_canvas().origin
		if screen.grow(-64.0).has_point(guard):
			return "brake"
	return "attack" if rider.can_land_cut(foe, INF, 0.22) else ""
