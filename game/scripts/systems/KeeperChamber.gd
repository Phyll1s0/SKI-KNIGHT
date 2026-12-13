extends Node2D

const Door := preload("res://scenes/systems/RescueDoor.tscn")
const Court := preload("res://assets/generated/backgrounds/keeper_courts.webp")
const Sanctuary := preload("res://assets/generated/backgrounds/crown_sanctum.webp")
const Stone := preload("res://assets/generated/terrain/firn_section.webp")
const BlueIce := preload("res://assets/generated/terrain/cave_blue_wall_surface.png")
const Firn := preload("res://scripts/systems/Firn.gd")
const BOUNDS := Rect2(2800,-9400,1720,820)
const BED := 574.0
const THRESHOLD := Vector2(2950,-8826)
const HALLS := {
	"BlizzardHighlands":["wind_chapel","风眼礼堂","second_lock_wind_gate",Vector2(3280,220),"boss2_defeated"],
	"IceCave":["chain_crucible","铸锁炉心","giant_lock_room",Vector2(3860,780),"boss3_defeated"],
	"SnowyPeak":["crown_sanctum","无冠圣堂","snow_king_arena",Vector2(3230,320),"final_boss_defeated"],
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
	for room in definitions:
		if room.id == data[2]:
			room.exits.append(map.make_room_exit("enter_"+data[0],data[3],"up",data[0],"boss"))
	definitions.append({"id":data[0],"name":data[1],"rect":BOUNDS,"camera":BOUNDS,
		"challenge_flag":data[4],"show_title":false,
		"exits":[map.make_room_exit("return_"+data[0],THRESHOLD,"down",data[2],"boss","",data[4])]})
	var outside = Door.instantiate()
	outside.name = "CourtMouth"
	outside.position = data[3]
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
		map.add_child(door)
	inside.mouth.scale *= 0.78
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

func _draw() -> void:
	var frame := Rect2(-96,-90,1912,1000)
	if chapter == "SnowyPeak":
		draw_texture_rect(Sanctuary,Rect2(-96,-115,1912,940),false)
	else:
		var size := Court.get_size()
		var half := size.y*0.5
		draw_texture_rect_region(Court,frame,Rect2(0,(half if chapter=="IceCave" else 0.0)+2,size.x,half-4))
	var footing := BlueIce if chapter=="IceCave" else Stone
	var plate := Rect2(Vector2.ZERO,footing.get_size())
	if chapter=="IceCave": plate = plate.grow(-18)
	draw_texture_rect_region(footing,Rect2(-96,BED,1912,430),plate,Color("#94a9bd"))
	Firn.crest(self,PackedVector2Array([Vector2(-96,BED),Vector2(1816,BED)]),32 if chapter=="IceCave" else 62,Color("#c5dbeb") if chapter=="IceCave" else Color.WHITE)
