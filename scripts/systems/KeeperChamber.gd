extends Node2D

const Door := preload("res://scenes/systems/RescueDoor.tscn")
const Court := preload("res://assets/generated/backgrounds/keeper_courts.webp")
const Sanctuary := preload("res://assets/generated/backgrounds/crown_sanctum.webp")
const RIFT_SKY := preload("res://assets/generated/backgrounds/white_night_court.webp")
var _sky := 0.0
var _thaw: Tween
const Beds := preload("res://assets/generated/terrain/keeper_beds.webp")
const FOOTINGS := {"BlizzardHighlands":Rect2(0,5,1536,332),
	"IceCave":Rect2(0,343,1536,334), "SnowyPeak":Rect2(0,685,1536,337)}
const Firn := preload("res://scripts/systems/Firn.gd")
const BOUNDS := Rect2(2800,-9400,1720,820)
const BED := 574.0
const THRESHOLD := Vector2(2950,-8826)
const Course := preload("res://scripts/systems/FlagRun.gd")
const HALLS := {
	"BlizzardHighlands":["wind_chapel","风眼礼堂",Course.WIND_LANDING,Course.WIND_BELL,"boss2_defeated"],
	"IceCave":["chain_crucible","铸锁炉心","giant_lock_room",Vector2(3860,780),"boss3_defeated"],
	"SnowyPeak":["crown_sanctum","无冠圣堂",Course.CROWN_LANDING,Course.CROWN_BELL,"final_boss_defeated"],
}
var chapter: String
var return_door: Area2D
var trail_zoom := Vector2.ZERO

static func install(map: Node2D, definitions: Array[Dictionary], key: String) -> void:
	var data: Array = HALLS[key]
	var hall := new()
	hall.name = "KeeperChamber"
	hall.position = BOUNDS.position
	hall.chapter = key
	map.add_child(hall)
	var required := ""
	if key == "BlizzardHighlands": required = Course.WIND_PATH+"_crossed"
	if key == "SnowyPeak": required = Course.CROWN_PATH+"_crossed"
	for room in definitions:
		if room.id == data[2]:
			var entry: Dictionary = map.make_room_exit("enter_"+data[0],data[3],"up",data[0],"boss","",required)
			entry.passage_peer = THRESHOLD
			room.exits.append(entry)
	var back: Dictionary = map.make_room_exit("return_"+data[0],THRESHOLD,"down",data[2],"boss","",data[4])
	back.passage_peer = data[3]
	definitions.append({"id":data[0],"name":data[1],"rect":BOUNDS,"camera":BOUNDS,
		"challenge_flag":data[4],"show_title":false,
		"exits":[back]})
	var outside = Door.instantiate()
	outside.name = "CourtMouth"
	outside.position = data[3]
	outside.unlock_flag = required
	var inside = Door.instantiate()
	inside.name = "CourtReturn"
	inside.position = THRESHOLD
	inside.unlock_flag = data[4]
	outside.other = inside
	inside.other = outside
	for door in [outside,inside]:
		door.into_wall = true
		door.keeper_index = {"BlizzardHighlands":1, "IceCave":2, "SnowyPeak":3}[key]
		door.rider = map._player
		door.passage_verb = "出厅" if door == inside else "入厅"
		if key == "BlizzardHighlands":
			door.passage_verb = "回守风台" if door == inside else "进风眼礼堂"
		map.add_child(door)
	inside.mouth.scale *= 0.78
	if key == "SnowyPeak":
		outside.mouth.glimpse(Sanctuary, Vector2(0.397,0.49), Vector2(0.185,0.51))
		inside.mouth.glimpse(map.get_node("FlagRun").backdrop.texture, Vector2(0.80,0.38), Vector2(0.29,0.55))
	elif key == "BlizzardHighlands":
		outside.mouth.glimpse(Court, Vector2(0.50,0.21), Vector2(0.33,0.37))
		inside.mouth.glimpse(map.get_node("FlagRun").backdrop.texture, Vector2(0.82,0.27), Vector2(0.19,0.54))
	elif key == "IceCave":
		outside.mouth.glimpse(Court, Vector2(0.62,0.76), Vector2(0.29,0.35))
		const Ice := preload("res://assets/generated/backgrounds/ice_cave_painterly_backdrop.png")
		inside.mouth.glimpse(Ice, Vector2(0.32,0.44), Vector2(0.36,0.53))
	hall.return_door = inside
	map.register_court(data[0],data[4],outside.position)
	GameManager.story_flag_changed.connect(hall._flag_changed)
	hall._flag_changed(data[4], GameManager.has_story_flag(data[4]))

# Fire the introduction inside the court, never on the approach slope.
static func watch_entry(map: Node2D, entered: Callable) -> void:
	var trigger := Area2D.new()
	trigger.name = "CourtEntry"
	trigger.position = THRESHOLD + Vector2.UP * 60
	trigger.collision_layer = 0
	trigger.collision_mask = 2
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(180, 170)
	col.shape = shape
	trigger.add_child(col)
	trigger.body_entered.connect(func(body: Node):
		if body.is_in_group("player"):
			trigger.set_deferred("monitoring", false)
			entered.call()
	)
	map.add_child(trigger)

func _flag_changed(flag: String, value: bool) -> void:
	if flag == HALLS[chapter][4]:
		return_door.rider = get_parent()._player if value else null

func frame_room(room_id: String, camera: Camera2D) -> void:
	if camera == null: return
	if room_id == HALLS[chapter][0] and trail_zoom == Vector2.ZERO:
		trail_zoom = camera.zoom
		var view := camera.get_viewport_rect().size
		camera.zoom = Vector2.ONE*maxf(1.0,maxf(view.x/BOUNDS.size.x,view.y/BOUNDS.size.y))
	elif room_id != HALLS[chapter][0] and trail_zoom != Vector2.ZERO:
		camera.zoom = trail_zoom
		trail_zoom = Vector2.ZERO

func _ready() -> void:
	z_index = -4
	for block: Rect2 in [Rect2(-64,BED,1848,400),Rect2(-64,-64,76,700),
			Rect2(1708,-64,76,700),Rect2(-64,-70,1848,76)]:
		var wall := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = block.size
		col.shape = shape
		col.position = block.get_center()
		wall.add_child(col)
		add_child(wall)

func open_sky(clear: bool, instant := false) -> void:
	if _thaw:
		_thaw.kill()
	var target := 2.0 if clear else 1.0
	if instant:
		_sky = target
		queue_redraw()
	else:
		_thaw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_thaw.tween_method(_change_sky, _sky, target, 1.4)

func _change_sky(value: float) -> void:
	_sky = value
	queue_redraw()

func _draw() -> void:
	var frame := Rect2(-96,-90,1912,1000)
	if chapter == "SnowyPeak":
		draw_texture_rect(Sanctuary,Rect2(-96,-115,1912,940),false)
		if _sky > 0.0:
			var vista := Rect2(-68,-42,1856,BED+42)
			if _sky < 2.0:
				draw_texture_rect_region(RIFT_SKY, vista, Rect2(0,1,1536,509), Color(Color.WHITE,minf(1.0,_sky)))
			if _sky > 1.0:
				draw_texture_rect_region(RIFT_SKY, vista, Rect2(0,514,1536,509), Color(Color.WHITE,_sky-1.0))
	else:
		var size := Court.get_size()
		var half := size.y*0.5
		draw_texture_rect_region(Court,frame,Rect2(0,(half if chapter=="IceCave" else 0.0)+2,size.x,half-4))
	# Keep each arch, furnace or dial in one piece across the full duel.
	var foundation := Rect2(-96,BED,1912,345)
	draw_texture_rect_region(Beds,foundation,FOOTINGS[chapter])
	Firn.crest(self,PackedVector2Array([foundation.position,Vector2(foundation.end.x,BED)]),
		22 if chapter=="IceCave" else 29,Color("#d7efff") if chapter=="IceCave" else Color.WHITE)
