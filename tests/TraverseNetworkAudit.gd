extends "res://tests/SkiTraversalAudit.gd"

const NET:=preload("res://scripts/systems/TraverseLinks.gd")

func _ready() -> void:
	_run.call_deferred()

func _load_map(id: String) -> Node:
	var map=load(NET.scene_file(id)).instantiate()
	map.area_title=""
	get_tree().root.add_child(map)
	get_tree().current_scene=map
	return map

func _remove_map(map: Node) -> void:
	get_tree().current_scene=self
	map.free()

func _cross(stop: Area2D) -> Node:
	var target: String=stop.destination
	var rider = get_tree().current_scene.get_node("Player")
	var arrival := "%s at %s, skied to %s, ice=%s" % [stop.name, stop.global_position,
			rider.global_position, rider._on_ice_surface]
	_expect(InteractionFocus.focused==stop,"focus belongs to station "+stop.name)
	_expect(not rider._on_ice_surface, "station is on bare ice: " + arrival)
	_press_interact()
	for i in 250:
		await get_tree().physics_frame
		var scene:=get_tree().current_scene
		if is_instance_valid(scene) and scene.scene_file_path==target and not SceneManager.is_transitioning():
			# InteractionFocus picks a prompt on the first unblocked draw.
			# At 8 fps five physics steps can all precede that draw.
			await get_tree().process_frame
			await _frames(5)
			return scene
	# The caller can quit early when a transfer fails.
	var problem := "missed " + target + ": " + arrival
	push_error(problem)
	_expect(false, problem)
	return null

func _check_spans(map: Node) -> void:
	const Slope := preload("res://scripts/systems/RidgeContour.gd")
	var count := 0
	for arch in map.get_children():
		if not arch is MeshInstance2D or arch.z_index != -5: continue
		count += 1
		var points: PackedVector2Array = arch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in [0,points.size()-4]:
			var top := points[i]
			var foot := points[i+3]
			var floor_y: float = map.surface_at(foot.x)
			var flush := false
			for strip in map.strips:
				var edge := PackedVector2Array(strip[2])
				if top.x < edge[0].x or top.x > edge[-1].x: continue
				var height := Slope.height_at(edge,top.x)
				if absf(height+6.0-top.y)<1.0: flush = true
				elif height > top.y: floor_y = minf(floor_y,height)
			_expect(flush and absf(foot.y-floor_y-10.0)<1.0,
				map.name+" pier meets the next bank below "+str(top)+", foot "+str(foot)+" expected "+str(floor_y+10))
	_expect(count>=map.strips.size(),map.name+" every strip has a supporting bay")

func _check_dial(map: Node, open: bool) -> void:
	const Chart := preload("res://scripts/ui/MountainChart.gd")
	var dial = map.get_node("TraverseDial")
	var id: String = NET.HIGH[String(map.name)][0]
	var room = map.get_node("MapRooms/Room_"+id)
	var edges: Array = room.exits.filter(func(e): return e.has("required_flags"))
	_expect(edges.size()==1 and Chart.locked(edges[0]) != open and dial.is_open()==open,
		"map and physical gate agree on both plates and the keeper")
	_expect(room.contains_world_position(dial.position) and absf(map.high_surface(dial.position.x)-dial.position.y)<0.01,
		"high pass sits on its own shelf")
	var full = get_tree().get_first_node_in_group("full_map_ui")
	_expect(full._get_area_display_name(map)==NET.route_name(map.name),"no internal scene ID on the route map")
	for other in room.exits:
		if not other.has("destination_scene") or other.has("required_flags") or edges.is_empty(): continue
		var data: Dictionary = room.get_room_data()
		_expect(full._exit_bearing(data,edges[0]).distance_to(full._exit_bearing(data,other))>0.7,
			"both portals on the same ridge have legible bearings")

func _check_catch(map: Node, lower: String) -> void:
	Input.action_press("brake")
	await _frames(35)
	Input.action_release("brake")
	var mark = map.get_node("CatchPennant")
	var camera: Camera2D = map._player.get_node("Camera2D")
	var bottom := camera.get_screen_center_position().y + get_viewport().get_visible_rect().size.y / (2.0*camera.zoom.y)
	_expect(mark.position.y<bottom-12, "can see the landing before leaving the lip at "+str(mark.position))
	_expect(not GameManager.chart_has_room(map.scene_file_path,lower), "looking down does not reveal "+lower)

func _return_bearing(scene: Node, gate: Node) -> void:
	var route := preload("res://scripts/systems/MountainRoute.gd")
	var home: Dictionary = route.current(scene, scene._player.global_position, GameManager.current_room_id)
	_expect(home.get("key") == gate.name and home.get("title") == gate.destination_name
			and home.has("beyond"), "the sign we arrived at is an open way back to " + gate.destination_name)


func _missed_bridge() -> void:
	# A first visit can start on the high deck. It is possible to rest
	# in the valley with neither of the lower host latches open.
	var before := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag("traverse_open_blizzard_highlands")
	GameManager.set_story_flag("boss1_defeated")
	var west = _load_map(NET.WEST)
	await _frames(15)
	var p = west._player
	await _ski(p, 3420)
	var route := preload("res://scripts/systems/MountainRoute.gd")
	var way: Dictionary = route.current(west, p.global_position, GameManager.current_room_id)
	var sign = west.get_node("TraverseBlizzardHighlands")
	_expect(way.get("key") == sign.name and way.has("approach"), "give the takeoff for the only open gate")
	if way.has("approach"):
		await _ski(p, way.approach.x)
		await _hop_toward("move_left", 26)
		await _ski(p, sign.position.x)
		_expect(InteractionFocus.focused == sign and sign.is_open(), "jump at the mapped lip reaches the highland sign")
		way = route.current(west, p.global_position, GameManager.current_room_id)
		_expect(not way.has("approach"), "on the upper deck there is no need to jump")
	_remove_map(west)
	await _frames(4)
	SaveSystem.apply_progress(before, true)


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("TraverseNetworkAudit needs a disposable profile")
		get_tree().quit(2)
		return
	var west=_load_map(NET.WEST)
	var p=west._player
	await _frames(20)
	_check_spans(west)
	_check_dial(west,false)
	await _ski(p,875)
	await _hop_toward("move_right",32)
	await _ski(p,2306)
	await _check_catch(west,"pack_shelf")
	_expect(not GameManager.is_room_discovered(west.scene_file_path,"pack_basin"),"no one-frame visit to the valley on the high road")
	await _ski(p,875)
	var highland=west.get_node("TraverseBlizzardHighlands")
	GameManager.set_story_flag(highland.latch,true)
	_expect(not highland.is_open(),"a station latch alone cannot grant access to a later chapter")
	GameManager.set_story_flag(highland.latch,false)
	await _ski(p,2800)
	var closed=west.get_node("TraverseGlacierMaze")
	_expect(not closed.is_open() and InteractionFocus.focused==closed,"a first crossing cannot open a host latch from the wrong side")
	for repeat in 2:
		_press_interact()
		await _frames(128)
		var note = west.get_node("HUD").dialogue
		_expect(note.visible and "冰斗宿营地" in note.line.text and not closed.is_open(),
				"reading the far latch twice leaves a clear way back with no unlock")
		_press_interact()
		await _frames(24)
		_expect(not note.visible, "dismiss the sign")
	_expect(not SceneManager.is_transitioning() and get_tree().current_scene==west,"closed station cannot change scene")
	await _ski(p,3420)
	_expect(west.get_node("TraverseRest").has_nearby_player() and GameManager.respawn_scene==west.scene_file_path,"lower road reaches a live checkpoint")
	_expect(SaveSystem.slot_label(SaveSystem.active_slot).begins_with("横山驮道"),"save slot carries the local trail name")
	var old_id: int=west.get_instance_id()
	_expect(SaveSystem.load_save(),"continue reads the pack-road rest")
	for i in 230:
		await get_tree().physics_frame
		var current:=get_tree().current_scene
		if current!=null and current.get_instance_id()!=old_id and not SceneManager.is_transitioning():
			west=current
			p=west._player
			break
	await _frames(12)
	_expect(west.get_instance_id()!=old_id and west.scene_file_path==NET.scene_file(NET.WEST) and west.get_node("TraverseRest").has_nearby_player() and p.is_on_floor() and GameManager.player_hp==GameManager.player_max_hp,"continue places the knight at the same shelter without fall damage")
	await _ski(p,5660)
	_expect(InteractionFocus.focused==west.get_node("TraverseCol") and not west.get_node("TraverseCol").is_open(),"end of the low road cannot bypass the second lock")
	await _ski(p,875)
	await _hop_toward("move_right",32)
	await _ski(p,2140)
	_expect(InteractionFocus.focused==west.get_node("SurveyRecord") and GameManager.current_room_id=="pack_crown","west high line reaches its bearing with a normal jump: "+str(p.position))
	_press_interact()
	await _frames(45)
	_check_dial(west,false)
	_expect(west.get_node("TraverseDial").survey._pieces==Vector2.RIGHT,"west plate lights only the sun")
	await _ski(p,2306)
	await _hop_toward("move_right",38)
	await _ski(p,4190)
	_expect(GameManager.current_room_id=="pack_crown" and InteractionFocus.focused==west.get_node("TraverseBlizzardHighlands"),"crossing the broken arch reaches the upper highland station: "+str(p.position))
	p.travel_rescue_passage(Vector2(2370,480))
	Input.action_press("brake")
	await _frames(70)
	Input.action_release("brake")
	_expect(p.is_on_floor() and GameManager.current_room_id=="pack_shelf","a missed upper jump lands on the intermediate bench")
	await _ski(p,3420)
	_expect(west.get_node("TraverseRest").has_nearby_player(),"the catch bench feeds back to the low stop")
	_remove_map(west)
	await _frames(3)
	await _missed_bridge()
	for origin: String in NET.STOPS:
		var s: Array=NET.STOPS[origin]
		if not String(s[6]).is_empty(): GameManager.set_story_flag(s[6],true)
		var home=_load_map(origin)
		p=home._player
		await _frames(12)
		p.travel_rescue_passage(s[2]+Vector2(-55,-55))
		await _ski(p,s[2].x)
		_expect(GameManager.current_room_id==s[1],origin+": station is in the declared room: "+GameManager.current_room_id)
		var road=await _cross(home.get_node("Traverse"+origin))
		if road==null:
			_remove_map(home)
			continue
		var latch:="traverse_open_"+origin.to_snake_case()
		_expect(GameManager.has_story_flag(latch) and road._player.position.distance_to(s[5])<43 and road._player.is_on_floor(),origin+": named arrival is beside the matching station: "+str(road._player.position))
		var file:=FileAccess.open(SaveSystem.SAVE_PATH,FileAccess.READ)
		_expect(file!=null and JSON.parse_string(file.get_as_text()).story_flags.get(latch,false),origin+": latch persisted")
		_return_bearing(road, road.get_node("Traverse"+origin))
		var back=await _cross(road.get_node("Traverse"+origin))
		if back!=null:
			_expect(back._player.position.distance_to(s[2])<55 and back._player.is_on_floor(),origin+": arrives back on the original route, not its default spawn: "+str(back._player.position))
			_remove_map(back)
		else: _remove_map(road)
		await _frames(3)
	var trailhead=_load_map("TestMap")
	trailhead._player.travel_rescue_passage(Vector2(6030,290))
	await _ski(trailhead._player,6080)
	west=await _cross(trailhead.get_node("TraverseTestMap"))
	if west==null:
		get_tree().quit(1)
		return
	await _ski(west._player,2800)
	var bivouac=await _cross(west.get_node("TraverseGlacierMaze"))
	if bivouac==null:
		get_tree().quit(1)
		return
	_expect(GameManager.current_room_id=="cirque_bivouac","the pack road connects the training mountain directly to the glacier camp")
	west=await _cross(bivouac.get_node("TraverseGlacierMaze"))
	if west==null:
		get_tree().quit(1)
		return
	p=west._player
	await _ski(p,5660)
	var east=await _cross(west.get_node("TraverseCol"))
	if east!=null:
		p=east._player
		_expect(GameManager.current_room_id=="north_col" and p.position.distance_to(Vector2(190,700))<50,"the saddle joins the two maps west to east")
		var incline = east.get_node("Incline")
		var landing := Vector2(1180, east.surface_at(1180))
		await _frames(103)
		_expect(incline.position.distance_to(landing + Vector2.DOWN * 10) < 1.0, "north lift waits for a rider")
		await _ski(p,1180)
		_expect(absf(p.position.x - landing.x) < 30 and p.is_on_floor(), "stop on the level cradle")
		Input.action_press("brake")
		for i in 760:
			await get_tree().physics_frame
			if p.position.y<489 and incline.position.x>1540: break
		Input.action_release("brake")
		_expect(p.position.y < 489 and p.is_on_floor(), "incline carries the skis, not just the rig")
		await _ski(p,3200)
		_expect(InteractionFocus.focused==east.get_node("SurveyRecord") and GameManager.current_room_id=="north_rail","ride the north incline onto the cornice: "+str(p.position))
		_check_spans(east)
		_check_dial(east,false)
		_press_interact()
		await _frames(6)
		_expect(not east.get_node("TraverseDial").is_open(),"stay on the ridge while the plate is in flight")
		await _frames(85)
		_check_dial(east,true)
		var purse := GameManager.gold
		var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
		for key in NET.DIAL.FLAGS:
			_expect(saved.story_flags.get(key,false),"plate saved before travel: "+key)
		GameManager.set_story_flag(NET.SADDLE_LOCK,false)
		_check_dial(east,false)
		GameManager.set_story_flag(NET.SADDLE_LOCK,true)
		await _ski(p,3032)
		west=await _cross(east.get_node("TraverseDial"))
		if not west:
			get_tree().quit(1)
			return
		_check_dial(west,true)
		_expect(GameManager.current_room_id=="pack_crown" and not west.get_node("SurveyRecord").can_focus(),"return above the bridge without another pickup")
		east=await _cross(west.get_node("TraverseDial"))
		if not east:
			get_tree().quit(1)
			return
		p=east._player
		_expect(GameManager.current_room_id=="north_rail" and GameManager.gold==purse,"return to the north cornice without another reward")
		await _ski(p,3340)
		await _check_catch(east,"north_steps")
		await _hop_toward("move_right",38)
		await _ski(p,5870)
		_expect(InteractionFocus.focused==east.get_node("TraverseSnowyPeak"),"upper traverse reconnects at the summit road")
		await _ski(p,4380)
		_expect(east.get_node("TraverseRest").has_nearby_player() and not p._is_on_ice_surface()
				and p.is_on_floor() and absf(p.velocity.x) < 5, "stop on snow at the northern fire after the ice")
		await _ski(p,2580)
		_expect(InteractionFocus.focused==east.get_node("TraverseIceCave"),"return via the continuous lower fan")
		await _ski(p,2718)
		await _hop_toward("move_right",32)
		await _ski(p,3420)
		_expect(GameManager.current_room_id=="north_steps","the third line climbs from the foundry siding: "+str(p.position))
		await _ski(p,3894)
		await _hop_toward("move_right",34)
		await _ski(p,4270)
		_expect(p.position.y<585 and p.is_on_floor(),"the miner stair joins the eastern high trail: "+str(p.position))
		await _ski(p,190)
		var return_west=await _cross(east.get_node("TraverseCol"))
		if return_west!=null:
			_expect(GameManager.current_room_id=="pack_col","the saddle also works east to west")
			_remove_map(return_west)
		else: _remove_map(east)
	else: _remove_map(west)
	await _frames(150)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("TRAVERSE_NETWORK_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
