extends Area2D
# Low-damage hazard for readable route pressure. It avoids knockback by
# reporting zero hit source position to Player.take_damage().

@export var damage: int = 8
@export var cooldown: float = 1.1
@export var source_name: String = "冰刺陷阱"
@export var melt_flag := ""

var _recent_hits: Dictionary = {}

func _ready() -> void:
	collision_layer = 0
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	body_entered.connect(_on_body_entered)
	if not melt_flag.is_empty():
		GameManager.story_flag_changed.connect(_on_flag_changed)
		_on_flag_changed(melt_flag, GameManager.has_story_flag(melt_flag))

func _on_flag_changed(flag: String, melted: bool) -> void:
	if flag != melt_flag:
		return
	visible = not melted
	set_deferred("monitoring", not melted)

func _process(delta: float) -> void:
	for key in _recent_hits.keys():
		_recent_hits[key] = float(_recent_hits[key]) - delta
		if float(_recent_hits[key]) <= 0.0:
			_recent_hits.erase(key)

func _on_body_entered(body: Node) -> void:
	if not visible or not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var instance_id := body.get_instance_id()
	if float(_recent_hits.get(instance_id, 0.0)) > 0.0:
		return
	_recent_hits[instance_id] = cooldown
	body.take_damage(damage, Vector2.ZERO, source_name)
