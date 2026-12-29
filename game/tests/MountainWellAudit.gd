extends "res://tests/SkiTraversalAudit.gd"

const WELLS := preload("res://scripts/systems/MountainWell.gd")
const Contour := preload("res://scripts/systems/RidgeContour.gd")
var well: Node2D
var p: CharacterBody2D
var chapter: String

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("MountainWellAudit needs an isolated profile")
		get_tree().quit(2)
		return
	for region: String in WELLS.ROUTES:
		chapter = region
		var m = load("res://scenes/maps/"+region+".tscn").instantiate()
		m.area_title = ""
		get_tree().root.add_child(m)
		get_tree().current_scene = m
		well = m.get_node("MountainWell")
		p = m._player
		_check_galleries()
		if well.route.has("runout"): _check_vault(m)
		await _route(m)
		if region=="SnowyPeak":
			await _ski_approach(m)
		get_tree().current_scene = self
		m.free()
		await _frames(5)
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("MOUNTAIN_WELL_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_galleries() -> void:
	const Contour := preload("res://scripts/systems/RidgeContour.gd")
	const Hardware := preload("res://scripts/systems/TrailHardware.gd")
	var parts := [Hardware.Part.SHUTTLE, Hardware.Part.CRYSTAL, Hardware.Part.PACK]
	_expect(well.get_node("RefitCache")._keepsake()==parts[well.route.mark],chapter+" part is visible before collection")
	var floors: Array = well.route.ledges.slice(0,2) if well.route.key=="lune" else [well.route.bed,well.route.ledges[0]]
	_expect(well._turn_feet.size()==floors.size() and well._turn_pitch.size()==floors.size(),chapter+" both landings have a waymark")
	for i in well._turn_feet.size():
		var foot: Vector2 = well._turn_feet[i]
		var line := PackedVector2Array(floors[i])
		for dx in [-19.0,0.0,19.0]:
			var x: float = foot.x+dx
			_expect(x>=line[0].x and x<=line[-1].x and absf(foot.y+dx*tan(well._turn_pitch[i])-Contour.height_at(line,x))<2.0,
				chapter+" both feet of the waymark meet the slope at "+str(x))
	for port: Array in well.route.ports:
		var outside := well.get_node("Trail"+str(port[0]))
		var inside := well.get_node("Well"+str(port[0]))
		_expect(not outside.looking_out and inside.looking_out and outside.peer == inside and inside.peer == outside,
			chapter+" opposite views for the two ends of the passage")
		var into: Vector2 = outside.material.get_shader_parameter("sight")
		var back: Vector2 = inside.material.get_shader_parameter("sight")
		_expect(into.distance_to(back)>0.20 and int(into.y*3)==well.route.mark and int(back.y*3)==well.route.mark,
			chapter+" both views stay on the local mountain")
	var profiles: Array = well.route.ledges.duplicate()
	profiles.append(well.route.bed)
	var covered := {}
	for arch in well.get_children():
		if not arch is MeshInstance2D: continue
		_expect(arch.z_index < -3,chapter+" framing stays behind both routes")
		var mesh: PackedVector2Array = arch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var feet := [0,mesh.size()-4]
		if arch.texture == preload("res://scripts/systems/TrailUnderpass.gd").VAULTS:
			# A double arch has a third, central support. The lunar one
			# rests just beyond the left end of the ramp on the valley floor.
			feet.append(floori(mesh.size()/8.0)*4)
		for i: int in feet:
			var top := mesh[i]
			var foot := mesh[i+3]
			var seated := false
			for j in profiles.size():
				var line := PackedVector2Array(profiles[j])
				if top.x >= line[0].x and top.x <= line[-1].x:
					var lip := top.y-Contour.height_at(line,top.x)
					if lip >= 0 and lip <= 7: covered[j] = true
				if foot.x >= line[0].x and foot.x <= line[-1].x:
					var depth := foot.y-Contour.height_at(line,foot.x)
					if depth >= 0 and depth < 16: seated = true
			_expect(seated,chapter+" gallery pier sits on a snowbank: "+str(foot))
	for j in well.route.ledges.size():
		_expect(covered.has(j),chapter+" unsupported gallery "+str(j))

func _check_vault(map: Node2D) -> void:
	const Contour := preload("res://scripts/systems/RidgeContour.gd")
	var vault := well.get_node_or_null("UpperRunout/RecessedArch") as MeshInstance2D
	_expect(vault != null and vault.mesh != null,chapter+" upper route has a support")
	if vault == null or vault.mesh == null: return
	var roof := PackedVector2Array(well.route.runout)
	var bed: PackedVector2Array
	if chapter == "SnowyPeak":
		bed = map.get_node("SummitSpine/Profile").polygon.slice(0,-2)
	else:
		var gallery := map.get_node("MeltGalleryEast") as Node2D
		bed = gallery.transform * gallery.profile
	var vertices: PackedVector2Array = vault.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0,vertices.size(),4):
		var upper := map.to_local(vault.to_global(vertices[i]))
		var lower := map.to_local(vault.to_global(vertices[i+3]))
		var snow := upper.y - Contour.height_at(roof,upper.x)
		var depth := lower.y - Contour.height_at(bed,lower.x)
		_expect(snow >= 0 and snow < 4,chapter+" arch meets the snow lip at "+str(upper))
		_expect(depth >= 0 and depth < 16,chapter+" pier reaches the bank at "+str(lower))
	if chapter == "SnowyPeak":
		var door: Vector2 = well.route.ports[-1][2]
		_expect(absf((vertices[0].x+vertices[-1].x)*0.5-door.x)<1.0,"crescent lines up with moon gate")

func _await_focus(target: Node) -> void:
	# Focus is sampled at render time, after several physics ticks at low FPS.
	for i in 2:
		if InteractionFocus.focused==target: return
		await get_tree().process_frame

func _cross(door_name: String, destination: String) -> bool:
	var door = well.get_node(door_name)
	await _await_focus(door)
	if InteractionFocus.focused != door:
		failures.append(chapter+" cannot focus "+door_name+" from "+str(well.to_local(p.position))+" expected "+str(door.position))
		return false
	_expect(not door.prompt_label.visible and door.prompt_label.text == "穿过"
		and InteractionFocus.caption.text in ["", "穿过"], chapter+" a short local action without directions at "+door_name)
	_press_interact()
	_expect(p.is_traversing_depth(),chapter+" moves into the wall")
	Input.action_press("brake")
	await _frames(48)
	Input.action_release("brake")
	var landed: bool = p.is_on_floor() and GameManager.current_room_id==destination and not p.is_traversing_depth()
	_expect(landed,chapter+" "+door_name+" to "+destination+" got "+GameManager.current_room_id+" at "+str(p.position))
	return landed

func _move(x: float) -> void:
	await _ski(p,well.position.x+x)

func _route(m: Node2D) -> void:
	var ports: Array = well.route.ports
	var prefix := "rescue_"+String(well.route.key)+"_"
	var trail = well.get_node("Trail0")
	p.travel_rescue_passage(trail.global_position+Vector2(-40,-38))
	await _ski(p,trail.global_position.x)
	_expect(GameManager.current_room_id==ports[0][1],chapter+" entrance belongs to the lower trail")
	var camera: Camera2D = p.get_node("Camera2D")
	var exterior := camera.zoom
	if not await _cross("Trail0",prefix+"0"): return
	var interior := camera.zoom
	var hp := GameManager.player_hp
	match chapter:
		"BlizzardHighlands":
			await _move(1440)
			_expect(p.position.y-well.position.y<710,"wind reaches the vane gallery: "+str(well.to_local(p.position)))
			await _move(403)
			await _hop_toward("move_right",29)
			await _coast_from_refit("move_right")
		"IceCave":
			await _move(445)
			Input.action_press("brake")
			for i in 630:
				await get_tree().physics_frame
				if p.position.y-well.position.y<705: break
			Input.action_release("brake")
			await _move(965)
			_expect(GameManager.current_room_id==prefix+"1","the glacier hoist reaches the waterfall")
			if not await _cross("Well1","inspection_walk"): return
			if not await _cross("Trail1",prefix+"1"): return
			await _move(1490)
			await _hop_toward("move_left",27)
			await _coast_from_refit("move_left")
		"SnowyPeak":
			await _move(1035)
			await _hop_toward("move_right",27)
			await _move(1530)
			await _hop_toward("move_left",26)
			await _move(1110)
			var supply := well.get_node("GallerySupply")
			_expect(GameManager.current_room_id == prefix+"1" and not supply.can_focus(), "no full health prompt in the gallery")
			GameManager.take_damage(12)
			await _await_focus(supply)
			_expect(InteractionFocus.focused == supply, "gallery pack is on the middle ledge")
			_press_interact()
			await _frames(6)
			_expect(GameManager.player_hp == hp and supply.approach_radius() == 0, "gallery supply restores the rider")
			GameManager.take_damage(1)
			_press_interact()
			Input.action_press("brake")
			await _frames(90)
			Input.action_release("brake")
			_expect(GameManager.player_hp == hp-1 and not supply.can_focus(), "a fading supply cannot be used twice")
			hp = GameManager.player_hp
			await _moon_arch()
			await _moon_overshoot()
			await _moon_arch()
	await _move(ports[-1][3].x)
	_expect(GameManager.player_hp==hp,chapter+" calm interior traversal is safe")
	_expect(GameManager.current_room_id==prefix+"2",chapter+" upper route is separately discovered")
	_expect(camera.zoom == interior, chapter + " changed zoom across tiers")
	if not await _cross("Well2",ports[-1][1]): return
	_expect(camera.zoom == exterior, chapter + " retained the shaft view outside")
	if chapter=="SnowyPeak":
		_expect(not m._final_boss_fight_active and p.position.x<2400,"the moon route stays before the arena")
	if chapter=="IceCave":
		_expect(not m._dark_ambush_active,"the balcony does not trigger the sealed ambush underneath")
	var upper = well.get_node("Trail2")
	if chapter!="BlizzardHighlands":
		var end_x: float = well.route.runout[-1].x
		await _ski(p,end_x-35)
		_expect(p.is_on_floor() and absf(p.position.x-end_x+35)<24 and p.position.y<well.route.runout[-1].y,chapter+" upper lip is skiable")
		await _ski(p,upper.global_position.x)
	if not await _cross("Trail2",prefix+"2"): return
	_expect(camera.zoom == interior, chapter + " inconsistent return framing")
	if chapter=="SnowyPeak":
		hp = GameManager.player_hp
		# Coming back through the upper mouth, compare idle with a short push.
		await _frames(90)
		_expect(InteractionFocus.focused==well.get_node("Well2"), "an idle arrival stays on the moon terrace")
		Input.action_press("move_right")
		await _frames(30)
		Input.action_release("move_right")
		await _frames(100)
		var sole := well.to_local(p.position)+Vector2.DOWN*24
		_expect(p.is_on_floor() and sole.x>1790 and sole.y<500,"coasting off the lip rests on the shoulder")
		await _hop_toward("move_left",32)
		await _move(1660)
		_expect(InteractionFocus.focused==well.get_node("Well2") and GameManager.player_hp==hp,"one jump regains the terrace")
		await _move(1051)
		_expect(GameManager.current_room_id==prefix+"1" and p.is_on_floor() and GameManager.player_hp==hp,"a missed moon arch drops onto the westbound ledge")
		# A running jump from the middle must pass below the new west lip.
		await _move(435)
		Input.action_press("move_right")
		for i in 140:
			if well.to_local(p.position).x>=1130: break
			await get_tree().physics_frame
		_expect(p.is_on_floor() and p.velocity.x>550, "carry downhill speed into the jump")
		await _hop_toward("move_right",55)
		var foot := well.to_local(p.position)+Vector2.DOWN*24
		_expect(foot.x>1520 and foot.y>500 and p.velocity.y>0,"one jump cannot bypass the west turn")
	# Check the lower mouth in reverse without depending on a particular descent.
	p.travel_rescue_passage(well.get_node("Well0").global_position+Vector2.UP*38)
	await _move(ports[0][3].x)
	await _cross("Well0",ports[0][1])

# A turn needs room for the full runner beyond the 14-unit body.
func _check_tips() -> void:
	var view := get_viewport().get_visible_rect()
	var screen := get_viewport().get_canvas_transform()
	for side in [-1, 1]:
		var tip := p.global_position + Vector2(48 * side, 24)
		_expect(view.has_point(screen * tip), chapter + " clipped a ski at the buttress")


func _coast_from_refit(action: String) -> void:
	# Repeat the natural approach with the local part in hand. Release the
	# direction on the first prompt without applying the brake or using F.
	var cache = well.get_node("RefitCache")
	var gate := well.get_node("Well2")
	await _move(well.route.cache.x)
	await _await_focus(cache)
	_expect(InteractionFocus.focused==cache, chapter+" upper part can be reached")
	Input.action_press("brake")
	_press_interact()
	await _frames(24)
	Input.action_release("brake")
	_expect(GameManager.has_story_flag(cache.cache_id), chapter+" collect the part before leaving")
	Input.action_press(action)
	for i in 150:
		await get_tree().physics_frame
		if InteractionFocus.focused==gate: break
	Input.action_release(action)
	_expect(InteractionFocus.focused==gate, chapter+" approach the upper opening from its cache")
	if chapter=="BlizzardHighlands":
		await _frames(360)
		_expect(p.is_on_floor() and absf(p.velocity.x)<2 and InteractionFocus.focused==gate,
			"the vane bank rolls the rider back to the skylight: "+str(well.to_local(p.position)))
		return
	await _frames(135)
	_check_tips()
	var sole := well.to_local(p.position)+Vector2.DOWN*24
	_expect(p.is_on_floor() and sole.x<100 and sole.y>395 and sole.y<500, "the west ice shoulder catches a missed exit")
	await _hop_toward("move_right",32)
	await _move(260)
	_expect(InteractionFocus.focused==gate, "one jump recovers the crystal opening")
	# Take the lower route instead. Cross while the moving basket is away.
	Input.action_press("move_left")
	await _frames(130)
	Input.action_release("move_left")
	var lift := well.get_node("GlacierLift") as Node2D
	for i in 550:
		if lift.position.y>991: break
		await get_tree().physics_frame
	_expect(lift.position.y>991, "the hoist can still return to the pool")
	Input.action_press("move_right")
	await _frames(10)
	Input.action_release("move_right")
	await _frames(125)
	_expect(p.is_on_floor() and GameManager.current_room_id=="rescue_prism_1",
		"the ice ramp feeds the waterfall without the hoist: "+str(well.to_local(p.position)))
	await _move(965)
	_expect(InteractionFocus.focused==well.get_node("Well1"), "the waterfall mouth stays reachable")
	await _move(1490)
	await _hop_toward("move_left",27)

func _moon_arch() -> void:
	await _move(478)
	_expect(GameManager.current_room_id=="rescue_lune_1","the returning balcony reaches the west window: "+str(well.to_local(p.position)))
	await _hop_toward("move_right",28)
	await _move(980)
	_expect(p.position.y-well.position.y<410,"the last jump reaches the moon ledge")
	await _hop_toward("move_right",37)

func _moon_overshoot() -> void:
	# Carry speed through the broken arch and past the east end without braking.
	var camera: Camera2D = p.get_node("Camera2D")
	var bottom := 0.0
	Input.action_press("move_right")
	for i in 280:
		await get_tree().physics_frame
		if bottom==0 and well.to_local(p.position).x>1790 and not p.is_on_floor():
			var center := well.to_local(camera.get_screen_center_position())
			bottom = center.y + get_viewport().get_visible_rect().size.y/(2*camera.zoom.y)
	Input.action_release("move_right")
	var sole := well.to_local(p.position)+Vector2.DOWN*24
	_expect(p.is_on_floor() and sole.x>1790 and sole.y>400 and sole.y<bottom-24
		and GameManager.current_room_id=="rescue_lune_2","the east shoulder catches the rider in view: "+str(sole))
	_check_tips()
	# Use the last grounded view, then project the actual touchdown
	# into it. Leave a ski length of snow on either side in the frame.
	var last := get_viewport().get_canvas_transform()
	var departed := false
	var landed := false
	var zoom := camera.zoom
	Input.action_release("brake")
	Input.action_press("move_left")
	for i in 180:
		await get_tree().physics_frame
		_expect(camera.zoom == zoom, "no zoom change in midair")
		if not p.is_on_floor():
			departed = true
		elif departed:
			landed = true
			break
		else:
			last = get_viewport().get_canvas_transform()
	Input.action_release("move_left")
	var x := well.to_local(p.position).x
	var ledge := PackedVector2Array(well.route.ledges[1])
	var area := get_viewport().get_visible_rect().grow(-36)
	for dx in [-36, 0, 36]:
		var target := well.to_global(Vector2(x+dx, Contour.height_at(ledge, x+dx)))
		_expect(area.has_point(last * target), "west landing crowded against screen edge: " + str(last * target))
	_expect(landed and p.is_on_floor() and GameManager.current_room_id=="rescue_lune_1",
		"the shoulder feeds the westbound gallery")
	await _move(1190)

func _ski_approach(m: Node2D) -> void:
	# Isolate the geometry from combat, leaving the wind and collision active.
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if m.is_ancestor_of(enemy): enemy.process_mode = Node.PROCESS_MODE_DISABLED
	await _ski(p,638)
	_expect(p.position.x<665 and p.is_on_floor(),"moon doorway connects downhill to the station")
	await _ski(p,910)
	_expect(InteractionFocus.focused==well.get_node("Trail0"),"the moon gate is on the main slope, not a jump pad")
	await _ski(p,1370)
	_expect(InteractionFocus.focused==m.get_node("RescuePassage/TrailMouth"),"ground trail feeds directly into the old rescue door")
	await _ski(p,2500)
	_expect(m.get_node("SavePoint3").has_nearby_player() and p.is_on_floor(),"uninterrupted ascent to the final rest: "+str(p.position))
	await _ski(p,2810)
	_expect(p.is_on_floor() and absf(p.position.x-2810)<24 and p.position.y<310,"summit snow meets the arena floor: "+str(p.position))
