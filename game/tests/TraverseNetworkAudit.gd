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
	_expect(InteractionFocus.focused==stop,"focus belongs to station "+stop.name)
	_press_interact()
	for i in 250:
		await get_tree().physics_frame
		var scene:=get_tree().current_scene
		if is_instance_valid(scene) and scene.scene_file_path==target and not SceneManager.is_transitioning():
			await _frames(5)
			return scene
	_expect(false,"interaction did not arrive at "+target)
	return null

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("TraverseNetworkAudit needs a disposable profile")
		get_tree().quit(2)
		return
	var west=_load_map(NET.WEST)
	var p=west._player
	await _frames(20)
	var highland=west.get_node("TraverseBlizzardHighlands")
	GameManager.set_story_flag(highland.latch,true)
	_expect(not highland.is_open(),"a station latch alone cannot grant access to a later chapter")
	GameManager.set_story_flag(highland.latch,false)
	await _ski(p,2800)
	var closed=west.get_node("TraverseGlacierMaze")
	_expect(not closed.is_open() and InteractionFocus.focused==closed,"a first crossing cannot open a host latch from the wrong side")
	_press_interact()
	await _frames(8)
	_expect(not SceneManager.is_transitioning() and get_tree().current_scene==west,"closed station cannot change scene")
	await _ski(p,3420)
	_expect(west.get_node("TraverseRest").has_nearby_player() and GameManager.respawn_scene==west.scene_file_path,"lower road reaches a live checkpoint")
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
		await _ski(p,1180)
		Input.action_press("brake")
		for i in 760:
			await get_tree().physics_frame
			if p.position.y<489 and east.get_node("Incline").position.x>1540: break
		Input.action_release("brake")
		await _ski(p,3200)
		_expect(InteractionFocus.focused==east.get_node("SurveyRecord") and GameManager.current_room_id=="north_rail","ride the north incline onto the cornice: "+str(p.position))
		await _ski(p,3340)
		await _hop_toward("move_right",38)
		await _ski(p,5870)
		_expect(InteractionFocus.focused==east.get_node("TraverseSnowyPeak"),"upper traverse reconnects at the summit road")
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
