extends "res://scripts/systems/InteractionTarget.gd"

var other: Area2D
var unlock_flag := ""
var opens_from_here := false
var caption := ""
var rider: CharacterBody2D
var into_wall := false
var depth_marks := 1
var passage_verb := "穿过"
var stone := Color("#728d96")
var sill := Vector2.ZERO

func _ready() -> void:
	add_to_group("room_shortcut")
	GameManager.story_flag_changed.connect(_flag_changed)
	KeybindManager.prompt_changed.connect(_refresh)
	if into_wall:
		z_index = -1
		prompt_label.z_index = 12
		$Bell.position.x = -43.0
	_refresh()

func locked() -> bool:
	return not unlock_flag.is_empty() and not GameManager.has_story_flag(unlock_flag)

func can_focus() -> bool:
	return is_instance_valid(rider) and not rider.is_traversing_depth() and (not into_wall or rider.is_on_floor()) and absf(rider.global_position.x-global_position.x) < 87 and absf(rider.global_position.y-global_position.y) < 85

func use_focused() -> void:
	if not can_focus() or not is_instance_valid(other):
		return
	if locked() and not opens_from_here:
		NotificationManager.show_item_acquired("从另一侧闩住了", caption)
		return
	if locked():
		GameManager.set_story_flag(unlock_flag,true)
		SaveSystem.save()
	if into_wall:
		rider.enter_depth_passage(global_position, other.global_position + Vector2.UP*24.5)
		return
	rider.travel_rescue_passage(other.global_position + Vector2.UP*33)
	var map := rider.get_parent()
	map._refresh_room_membership()
	var camera := rider.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.reset_smoothing()
		camera.force_update_scroll()

func _flag_changed(flag: String, _value: bool) -> void:
	if flag == unlock_flag:
		_refresh()

func _refresh() -> void:
	$Bell.latched = locked() and not opens_from_here
	var action := "抬闩" if locked() and opens_from_here else ("察看" if locked() else passage_verb)
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"), action]

func _draw() -> void:
	if not into_wall: return
	var rim := PackedVector2Array([Vector2(-58,1+sill.x),Vector2(-54,-55),Vector2(-39,-94),Vector2(-13,-105),
		Vector2(24,-102),Vector2(50,-70),Vector2(56,-36),Vector2(56,1+sill.y)])
	var back := Vector2(8,-38)
	draw_colored_polygon(rim,stone.darkened(0.63))
	var outer := rim
	for layer in 4:
		var inner := PackedVector2Array()
		for p in rim: inner.append(back.lerp(p,0.85-layer*0.16))
		for i in range(1,rim.size()):
			var face := PackedVector2Array([outer[i-1],outer[i],inner[i],inner[i-1]])
			draw_colored_polygon(face,stone.darkened(0.10+0.16*layer+0.045*(i%3)))
		outer = inner
	draw_colored_polygon(outer,Color("#111d27"))
	draw_polyline(rim,stone.lightened(0.32),2,true)
	draw_polyline(PackedVector2Array([rim[2]+Vector2(-1,2),rim[3],rim[4],rim[5].lerp(rim[4],0.6)]),Color("#c0ccca"),3,true)
	for i in depth_marks:
		var n := Vector2(3+i*8,-102)
		draw_line(n,n+Vector2(-3,10),Color("#e9b978"),2.5,true)
	for x in [-43,-22,22,43]:
		var foot := Vector2(x,1+lerpf(sill.x,sill.y,(x+56.0)/112.0))
		draw_line(foot,back.lerp(foot,0.38),stone.darkened(0.42),1.6,true)
