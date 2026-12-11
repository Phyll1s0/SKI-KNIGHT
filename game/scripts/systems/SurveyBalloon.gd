extends "res://scripts/systems/InteractionTarget.gd"

const ART := preload("res://scripts/systems/AlpineStructures.gd")
const TRAVEL := 4.4
var docks: PackedVector2Array
var rider: CharacterBody2D
var dock := 0
var elapsed := -1.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	position = docks[0]
	var rim := Sprite2D.new()
	rim.texture = ART.WORKS
	rim.region_enabled = true
	rim.region_rect = Rect2(ART.BALLOON.position+Vector2(0,418),Vector2(323,58))
	rim.scale = Vector2(150,221)/ART.BALLOON.size
	rim.position.y = 3.0-29.0*rim.scale.y
	rim.z_index = 12
	rim.self_modulate = Color("#e7e8ed")
	add_child(rim)
	_update_caption()
	KeybindManager.prompt_changed.connect(_update_caption)
	set_physics_process(false)

func _update_caption() -> void:
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"),"乘往东风鞍口" if dock==0 else "乘回探空台"]

func can_focus() -> bool:
	return elapsed<0 and is_instance_valid(rider) and rider.is_on_floor() and not rider.is_traversing_depth() and rider.global_position.distance_to(global_position+Vector2.UP*18)<72

func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked(): return
	rider.travel_rescue_passage(global_position+Vector2.UP*20)
	rider.aboard_balloon = true
	rider.sprite.frame = 5
	rider.get_node("Sprite2D/TwinSkis").hide()
	elapsed = 0
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	elapsed = minf(TRAVEL,elapsed+dt)
	var t := smoothstep(0,1,elapsed/TRAVEL)
	position = docks[dock].lerp(docks[1-dock],t)-Vector2.DOWN*212*sin(PI*t)
	rider.global_position = global_position+Vector2.UP*20
	if elapsed>=TRAVEL:
		dock = 1-dock
		elapsed = -1
		rider.aboard_balloon = false
		rider.get_node("Sprite2D/TwinSkis").show()
		rider.travel_rescue_passage(global_position+Vector2(36 if dock==1 else -36,-29))
		_update_caption()
		set_physics_process(false)

func _draw() -> void:
	ART.stamp(self,ART.BALLOON,Vector2.DOWN*3,Vector2(150,221),Color("#e7e8ed"))
