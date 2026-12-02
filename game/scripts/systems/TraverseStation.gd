extends "res://scripts/systems/InteractionTarget.gd"

var destination := ""
var landing := ""
var destination_name := ""
var latch := ""
var boss := ""
var from_home := false
var rider: CharacterBody2D

func _ready() -> void:
	GameManager.story_flag_changed.connect(_changed)
	KeybindManager.prompt_changed.connect(_refresh)
	_refresh()

func boss_closed() -> bool:
	return not boss.is_empty() and not GameManager.has_story_flag(boss)

func is_open() -> bool:
	return not boss_closed() and (from_home or latch.is_empty() or GameManager.has_story_flag(latch))

func can_focus() -> bool:
	return is_instance_valid(rider) and rider.is_on_floor() and not rider.is_traversing_depth() and absf(rider.global_position.x-global_position.x)<78 and absf(rider.global_position.y-global_position.y)<63

func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked(): return
	if not is_open():
		NotificationManager.show_item_acquired(destination_name,"山锁未解。" if boss_closed() else "门闩在对面的路站。")
		return
	if from_home and not GameManager.has_story_flag(latch):
		GameManager.set_story_flag(latch,true)
		SaveSystem.save()
	SceneManager.go_to(destination,landing)

func _changed(flag: String, _on: bool) -> void:
	if flag==latch or flag==boss: _refresh()

func _refresh() -> void:
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"),destination_name]
	queue_redraw()

func _draw() -> void:
	var iron := Color("#465b60")
	var brass := Color("#cca47a")
	draw_line(Vector2(-20,0),Vector2(-18,-91),iron,8,true)
	draw_line(Vector2(-36,-76),Vector2(22,-76),iron,6,true)
	draw_colored_polygon(PackedVector2Array([Vector2(-29,-90),Vector2(11,-90),Vector2(24,-82),Vector2(11,-74),Vector2(-29,-74)]),brass)
	draw_polyline(PackedVector2Array([Vector2(-20,-80),Vector2(-12,-87),Vector2(-6,-82),Vector2(0,-88),Vector2(6,-80)]),iron,2,true)
	draw_line(Vector2(-17,-62),Vector2(17,-62),iron,3,true)
	var tail := PackedVector2Array([Vector2(4,-62),Vector2(17,-62),Vector2(15,-33),Vector2(7,-39)]) if is_open() else PackedVector2Array([Vector2(4,-62),Vector2(30,-62),Vector2(24,-56),Vector2(4,-55)])
	draw_colored_polygon(tail,Color("#bb6251") if is_open() else Color("#82949b"))
	for h in [8,17,57]: draw_line(Vector2(-22,-h),Vector2(-15,-h),brass,2,true)
