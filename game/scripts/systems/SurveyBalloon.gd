extends "res://scripts/systems/InteractionTarget.gd"

const ART := preload("res://scripts/systems/AlpineStructures.gd")
const TRAVEL := 7.6
const FIRE := "cirque_burner_lit"
var flame := preload("res://scripts/systems/TrailHardware.gd").new()
var rim := Sprite2D.new()
var docks: PackedVector2Array
var rider: CharacterBody2D
var dock := 0
var elapsed := -1.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	position = docks[0]
	flame.part = flame.Part.FLAME
	flame.position.y = -76
	flame.visible = GameManager.has_story_flag(FIRE)
	add_child(flame)
	flame.scale *= 0.42
	GameManager.story_flag_changed.connect(_on_flag)
	rim.hide()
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
	var action := "乘往云上测风所" if dock == 0 else "乘回探空台"
	if not GameManager.has_story_flag(FIRE):
		action = "点燃引航灯" if _has_spark() else "察看引航灯"
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"),action]

func _has_spark() -> bool:
	return GameManager.has_story_flag("cirque_matches") or GameManager.has_story_flag("glacier_melt_beacon_lit")

func _on_flag(id: String, lit: bool) -> void:
	if id in [FIRE,"cirque_matches","glacier_melt_beacon_lit"]:
		if id == FIRE: flame.visible = lit
		_update_caption()

func can_focus() -> bool:
	if elapsed >= 0 or not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	var gap := rider.global_position-global_position
	return absf(gap.x) < 137 and absf(gap.y+24) < 52

func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked(): return
	if not GameManager.has_story_flag(FIRE):
		if not _has_spark():
			NotificationManager.show_item_acquired("引航灯","湿透的灯芯，空锡盒上印着一顶红帐篷。")
			return
		GameManager.set_story_flag(FIRE)
		SoundManager.play_narrative_chime()
		SaveSystem.save()
		return
	rider.travel_rescue_passage(global_position+Vector2.UP*20)
	rider.aboard_balloon = true
	rim.show()
	rider.sprite.frame = 5
	rider.sprite.rotation = 0
	rider.sprite.position = Vector2.ZERO
	rider.sprite.flip_h = dock == 1
	rider.get_node("Sprite2D/TwinSkis").hide()
	elapsed = 0
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	elapsed = minf(TRAVEL,elapsed+dt)
	var t := smoothstep(0,1,elapsed/TRAVEL)
	position = docks[dock].lerp(docks[1-dock],t)-Vector2.DOWN*458*sin(PI*t)
	flame.modulate.a = 0.85+0.15*sin(elapsed*12.0)
	rider.global_position = global_position+Vector2.UP*21
	if elapsed>=TRAVEL:
		dock = 1-dock
		elapsed = -1
		rider.aboard_balloon = false
		rim.hide()
		rider.get_node("Sprite2D/TwinSkis").show()
		rider.travel_rescue_passage(global_position+Vector2(36 if dock==1 else -36,-29))
		_update_caption()
		set_physics_process(false)

func _draw() -> void:
	ART.stamp(self,ART.BALLOON,Vector2.DOWN*3,Vector2(150,221),Color("#e7e8ed"))
