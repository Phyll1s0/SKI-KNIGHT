extends RefCounted

const STATION := preload("res://scenes/systems/TraverseStation.tscn")
const SPAWN := preload("res://scripts/systems/SpawnPoint.gd")
const SnowCrossing := preload("res://scripts/systems/SnowCrossing.gd")
const WEST := "PackTraverse"
const EAST := "NorthTraverse"
const SADDLE_LOCK := "boss2_defeated"
const DIAL := preload("res://scripts/systems/SurveyPass.gd")
const HIGH := {WEST:["pack_crown",1985.0],EAST:["north_rail",3032.0]}
# Local room, far room, physical station positions and the main-line lock.
const STOPS := {
	"TestMap":["悬空运邮桥","mail_viaduct",Vector2(6080,336),WEST,"pack_yard",Vector2(230,738),""],
	# Keep the crossing on the level snow beyond the amber crystal.
	"GlacierMaze":["冰斗宿营地","cirque_bivouac",Vector2(6018,916),WEST,"pack_basin",Vector2(2800,934),""],
	"BlizzardHighlands":["北岸标尺廊","gauge_traverse",Vector2(6030,437),WEST,"pack_crown",Vector2(4190,554),"boss1_defeated"],
	"IceCave":["铸链厂冷模沟","die_bed",Vector2(6280,1620),EAST,"north_fan",Vector2(2580,930),"boss2_defeated"],
	"SnowyPeak":["朝圣山脊","pilgrimage_ridge",Vector2(553,880),EAST,"north_foot",Vector2(5870,674),"boss3_defeated"]
}
const SADDLES := {WEST:["pack_col",Vector2(5660,699)],EAST:["north_col",Vector2(190,700)]}

static func scene_file(id: String) -> String:
	return "res://scenes/maps/"+id+".tscn"

static func route_name(id: String) -> String:
	return "横山驮道" if id==WEST else "北壁冰脊"

static func install(map: Node2D) -> void:
	var here := map.scene_file_path.get_file().get_basename()
	for home: String in STOPS:
		var s: Array = STOPS[home]
		if here!=home and here!=s[3]: continue
		var outward := here==home
		var stop = _station(map,home,_home_stop(map,s[2]) if outward else s[5],s[3] if outward else home,route_name(s[3]) if outward else s[0],s[6])
		stop.from_home=outward
		stop.latch="traverse_open_"+home.to_snake_case()
		map.add_child(stop)
	if not SADDLES.has(here): return
	var next := EAST if here==WEST else WEST
	map.add_child(_station(map,"Col",SADDLES[here][1],next,route_name(next),SADDLE_LOCK))
	var at := _high_stop(map,here)
	var pass_gate = _station(map,"Dial",at,next,route_name(next),SADDLE_LOCK)
	pass_gate.survey = DIAL.new()
	pass_gate.survey.north = here == EAST
	pass_gate.survey.lock = SADDLE_LOCK
	pass_gate.survey.record = map.get_node("SurveyRecord")
	pass_gate.survey.rotation = (_high_stop(map,here,75)-_high_stop(map,here,-75)).angle()
	map.add_child(pass_gate)

static func _high_stop(map: Node2D, here: String, offset := 0.0) -> Vector2:
	var x: float = HIGH[here][1] + offset
	return Vector2(x, map.high_surface(x))

static func _home_stop(map: Node2D, at: Vector2) -> Vector2:
	if map.name == &"BlizzardHighlands":
		var bridge := map.get_node("SurveyLake/SurveyTrestle") as SnowCrossing
		var foot := bridge.to_local(map.to_global(at))
		foot.y = bridge.surface_y(foot.x)
		return map.to_local(bridge.to_global(foot))
	return at

static func _station(map: Node2D, key: String, at: Vector2, target: String, title: String, boss: String) -> Area2D:
	var marker := SPAWN.new()
	marker.name = "SurveyLink"+key
	marker.point_name = marker.name
	marker.position = at+Vector2.UP*26
	map.add_child(marker)
	var stop = STATION.instantiate()
	stop.name="Traverse"+key
	stop.position=at
	stop.rider=map.get_node("Player")
	stop.destination=scene_file(target)
	stop.destination_name=title
	stop.landing=marker.point_name
	stop.boss=boss
	return stop

static func append_exits(map: Node2D, rooms: Array[Dictionary]) -> void:
	var here := map.scene_file_path.get_file().get_basename()
	for home: String in STOPS:
		var s: Array = STOPS[home]
		if here!=home and here!=s[3]: continue
		var outward := here==home
		var flag := String(s[6]) if outward else "traverse_open_"+home.to_snake_case()
		_edge(map,rooms,s[1] if outward else s[4],_home_stop(map,s[2]) if outward else s[5],s[3] if outward else home,s[4] if outward else s[1],route_name(s[3]) if outward else s[0],flag)
	if SADDLES.has(here):
		var next := EAST if here==WEST else WEST
		_edge(map,rooms,SADDLES[here][0],SADDLES[here][1],next,SADDLES[next][0],route_name(next),SADDLE_LOCK,"right" if here==WEST else "left")
		_edge(map,rooms,HIGH[here][0],_high_stop(map,here),next,HIGH[next][0],route_name(next),SADDLE_LOCK,"up",DIAL.FLAGS)

static func _edge(map: Node2D, rooms: Array[Dictionary], local: String, at: Vector2, scene: String, target: String, title: String, flag: String, direction:="up", required: Array = []) -> void:
	for room in rooms:
		if room.id!=local: continue
		var e: Dictionary=map.make_room_exit(local+"_to_"+target,at,direction,target,"portal","",flag)
		e["destination_name"]=title
		e["destination_scene"]=scene_file(scene)
		if not required.is_empty(): e["required_flags"]=required
		room.exits.append(e)
		return
