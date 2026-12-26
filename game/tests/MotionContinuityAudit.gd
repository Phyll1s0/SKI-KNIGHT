extends "res://tests/LatePatrolAudit.gd"

# One real encounter per species. Sample the rendered page AND its cell:
# having many unused images in an atlas is not the same as playing them.
const ROSTER := preload("res://tests/RegionalRosterAudit.gd")
const TRAILS := {
	"TestMap": [
		["Enemy5",Vector2(3320,696),173],
		["Turret2",Vector2(5280,659),255],
		["PostRoadPatrol",Vector2(6720,788),134],
		["BellCourier",Vector2(4360,510),155],
	],
	"GlacierMaze": [
		["WeighhouseCat",Vector2(1812,764),284],
		["GalleryMoth",Vector2(1735,238),164],
		["FlumeScout",Vector2(2080,531),162],
		["GlacierGuard",Vector2(2075,234),185],
	],
	"BlizzardHighlands": [
		["GullyReel",Vector2(2300,994),167],
		["ShelfCaliper",Vector2(2476,528),168],
		["RidgeIbex",Vector2(2480,235),148],
		["VaneKite",Vector2(1374,532),179],
		["SummitWorkshop/WorkshopWarden",Vector2(2120,-13960),270],
	],
	"IceCave": [
		["GalleryMiner",Vector2(1853,428),155],
		["InspectionPress",Vector2(2830,1270),186],
		["CrystalShell",Vector2(1785,973),207],
		["WellListener",Vector2(3750,-2628),268],
		["ChainFoundry/Bell",Vector2(5785,1300),166],
		["SummitWorkshop/WorkshopWarden",Vector2(2540,-13960),209],
	],
	"SnowyPeak": [
		["PassDancer",Vector2(993,773),175],
		["StepOracle",Vector2(1910,673),253],
		["StairFalcon",Vector2(1555,724),184],
		["ArmoredIceBear1",Vector2(1580,294),540],
		["SummitWorkshop/WorkshopWarden",Vector2(2545,-13960),183],
	],
}

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	# The first turret volley starts on a random offset. Keep the hit frame reproducible here.
	seed(98937)
	GameManager.developer_mode_enabled = false
	TrailOptions.values.titles = false
	GameManager.story_flags.clear()
	var exercised := {}
	for stage: String in TRAILS:
		for entry: Array in TRAILS[stage]:
			var site := [stage,entry[1]]
			await _open(entry[0],site)
			var species: String = foe.scene_file_path.get_file().get_basename()
			exercised[species] = true
			await _watch(species,entry[2])
			var stepping: bool = "STEP_SHEET" in foe
			await _close()
			if stepping:
				await _interrupt(entry[0],site,false)
				await _interrupt(entry[0],site,true)
	for names: Array in ROSTER.STAGES.values():
		for species: String in names:
			_expect(exercised.has(species),species+" is not exercised")
	await _bear_swipe(Vector2(1496,316),false)
	await _bear_swipe(Vector2(1376,370),true)
	await _withdraw()
	_check_frost()
	for message in failures: push_error(message)
	if failures.is_empty(): print("MOTION_CONTINUITY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _watch(species: String, duration: int) -> void:
	var paint: Sprite2D = foe.get_node("Sprite2D")
	var elite: bool = foe.is_in_group("pass_elite")
	var seen := {}
	var steps := {}
	var release := {}
	var turns := 0
	var longest := 0
	var facing := paint.flip_h
	var last_change := 0
	var last_angle := 0.0
	var prior := []
	var crossed := false
	var returned := false
	for tick in duration:
		if species == "RedSailCaptain":
			# Watch the patrol cycle before drawing the dash, then jump past it.
			if tick == 73:
				Input.action_release("brake")
				Input.action_press("move_right")
			if tick == 137:
				Input.action_release("move_right")
				Input.action_press("brake")
			if tick == 161: Input.action_press("jump")
			if tick == 183: Input.action_release("jump")
		if species == "IceCat" and tick == 158:
			# Give it room to complete a stride after the close-range bite.
			Input.action_release("brake")
			Input.action_press("move_left")
		if species == "ListeningBell":
			if tick == 32: Input.action_press("jump")
			if tick == 54: Input.action_release("jump")
		await _frames(1)
		if paint.flip_h != facing:
			turns += 1
			facing = paint.flip_h
		if species == "ArmoredIceBear":
			if foe.global_position.x > 1650: crossed = true
			if crossed and foe.global_position.x < 1500: returned = true
		if not paint.is_visible_in_tree() or paint.modulate.a < 0.2:
			prior.clear()
			continue
		var pose := [paint.texture,paint.frame]
		seen[pose] = true
		# A curled roller turns with distance, even with a single closed shell.
		if prior != pose or (species == "ConeRoller" and absf(angle_difference(last_angle,paint.rotation)) > 0.18):
			prior = pose
			last_angle = paint.rotation
			last_change = tick
		longest = maxi(longest,tick-last_change+1)
		if elite and paint.texture == foe.recovery_sheet: release[paint.frame] = true
		if "STEP_SHEET" in foe and paint.texture == foe.STEP_SHEET:
			steps[paint.frame] = true
			_check_feet(paint)
	print("MOTION ",species," visible=",seen.size()," turns=",turns," hold=",longest," steps=",steps.size())
	_expect(seen.size() >= (15 if elite else 12),label+"animated approach, strike and return")
	_expect(turns <= 5,label+"no rapid flipping")
	if "STEP_SHEET" in foe: _expect(steps.size()==8,label+"complete footfall cycle")
	_expect(longest <= 36,label+"no prolonged still frame in combat")
	if elite:
		_expect(release.size()==6,label+"articulated follow-through")
	match species:
		"SkyWatch": _expect_page(seen,foe.BANK)
		"GlacierGuard": _expect_page(seen,foe.SLAM)
		"RedSailCaptain":
			for page in [foe.MARCH,foe.BEND,foe.DASH]: _expect_page(seen,page)
	if species == "ArmoredIceBear":
		_expect(returned,label+"runs back down the convex bank after passing the rider")

func _expect_page(seen: Dictionary, page: Texture2D) -> void:
	for i in 6:
		_expect(seen.has([page,i]),label+"missing "+page.resource_path.get_file()+" frame "+str(i))

func _bear_swipe(site: Vector2, interrupt: bool) -> void:
	await _open("ArmoredIceBear1",["SnowyPeak",site])
	var paint: Sprite2D = foe.sprite
	var left: bool = site.x < foe.global_position.x
	var sequence := []
	var closed := false
	for tick in 90:
		await _frames(1)
		if paint.texture != foe.SWIPE_SHEET:
			if sequence.is_empty(): continue
			closed = true
			break
		_check_feet(paint)
		if sequence.is_empty() or paint.frame != sequence.back():
			sequence.append(paint.frame)
		_expect(paint.flip_h == left,label+"faces the rider on either grade")
		var active: bool = foe.state == foe.State.SWIPE
		_expect(foe.attack_area.monitoring == active,label+"swipe timing")
		if active:
			_expect(paint.frame in [4,5,6],label+"only contact frames can deal damage")
		if interrupt and paint.frame == 4:
			foe.take_damage(1,rider.global_position)
			await _frames(1)
			closed = paint.texture != foe.SWIPE_SHEET and foe.state == foe.State.HURT
			break
	_expect(sequence == (range(5) if interrupt else range(8)),label+"planted swipe order "+str(sequence))
	_expect(closed and paint.hframes == 12 and is_zero_approx(paint.offset.x),label+"swipe resets cleanly")
	_expect(not foe.attack_area.monitoring,label+"no lingering swipe")
	await _close()

func _check_feet(paint: Sprite2D) -> void:
	var swipe: bool = "SWIPE_SHEET" in foe and paint.texture == foe.SWIPE_SHEET
	var shoe: Vector2 = foe.SWIPE_FEET[paint.frame] if swipe else foe.STEP_FEET[paint.frame]
	if "REACTIONS" in foe and paint.texture == foe.REACTIONS:
		shoe = foe.SUPPORT[paint.frame]
	var bounds := paint.get_rect()
	if paint.flip_h: shoe.x = bounds.size.x - shoe.x
	var sole := paint.to_global(bounds.position + shoe)
	var col: CollisionShape2D = foe.get_node("CollisionShape2D")
	var edge := col.shape.get_rect().end
	var d := col.to_local(sole) - Vector2.DOWN * edge.y
	_expect(absf(d.x) < 0.5 and d.y >= -3.1 and d.y <= edge.x*1.1+3.1,label+"foot shifts off the bank")

func _interrupt(id: String, site: Array, lethal: bool) -> void:
	await _open(id,site)
	var paint: Sprite2D = foe.sprite
	for tick in 190:
		if paint.texture == foe.STEP_SHEET: break
		await _frames(1)
	_expect(paint.texture==foe.STEP_SHEET,label+"interrupt during stride")
	_check_feet(paint)
	foe.take_damage(foe.hp if lethal else 1,rider.global_position)
	_expect(paint.texture!=foe.STEP_SHEET and is_zero_approx(paint.offset.x),label+"restores the combat atlas")
	_expect(foe._is_dead==lethal,label+"correct interruption state")
	if id == "Enemy5":
		await _watch_sentry([4,5,6,7] if lethal else [1,2,3], 21 if lethal else 12)
		if not lethal:
			_expect(foe.state != foe.State.HURT and paint.texture != foe.REACTIONS, label+"back on patrol")
			foe._start_brace()
			foe._attack_action_timer = 0.2
			foe.take_damage(1, foe.global_position + Vector2.RIGHT * foe._facing_dir * 40)
			await _watch_sentry([0,2,0,3], 12)
			_expect(foe.take_posture_damage(1),label+"broken stance")
			await _watch_sentry([1,5,6,2,0,3], 23)
			_expect(foe.state != foe.State.HURT and paint.texture != foe.REACTIONS, label+"rises after a break")
	else:
		await _frames(4)
	for area in ["AttackArea","PounceArea","ChargeArea"]:
		if foe.has_node(area):
			_expect(not foe.get_node(area).monitoring,label+"no live hit after interruption")
	await _close()

func _watch_sentry(expected: Array, ticks: int) -> void:
	var seen := []
	var paint: Sprite2D = foe.sprite
	for tick in ticks:
		await _frames(1)
		if paint.texture == foe.REACTIONS:
			_expect(not foe.attack_area.monitoring, label+"no strike in a reaction")
			_check_feet(paint)
			if seen.is_empty() or seen.back() != paint.frame:
				seen.append(paint.frame)
	_expect(seen == expected, label+"reaction "+str(seen)+" expected "+str(expected))

func _check_frost() -> void:
	var ball := preload("res://scenes/enemies/IceBall.tscn").instantiate()
	add_child(ball)
	ball.set_physics_process(false)
	var paint: Sprite2D = ball.sprite
	var hit: CollisionShape2D = ball.get_node("Area2D/CollisionShape2D")
	var radius: float = hit.shape.radius
	var page := paint.texture.get_image()
	var frames := {}
	ball.init(Vector2(-2,-1))
	for tick in 22:
		ball._physics_process(1.0/60)
		if frames.has(paint.frame): continue
		frames[paint.frame] = true
		var cell := Vector2i(paint.get_rect().size) * paint.frame_coords
		# The faint tail is not part of the hit. Locate the core from the art,
		# independently of the Sprite2D offset and travel direction.
		var core := cell + Vector2i(326,259)
		var pivot := paint.to_global(paint.get_rect().position + Vector2(core - cell))
		_expect(pivot.distance_to(hit.global_position) < 0.2,"frost centre follows its collision")
		_expect(page.get_pixelv(core).a > 0.95 and page.get_pixelv(cell).a < 0.01,"transparent frost sheet")
		var height := 0
		for y in int(paint.get_rect().size.y):
			if page.get_pixel(core.x,cell.y+y).a >= 0.4: height += 1
		_expect(absf(height * paint.scale.y - radius * 2.0) < 2.0,"frost silhouette matches its hit")
	_expect(frames.size()==6,"frost travels through every glint")
	ball.queue_free()

func _withdraw() -> void:
	await _open("BellCourier",["TestMap",Vector2(4360,510)])
	await _wait("TELL")
	await _frames(25)
	rider.travel_rescue_passage(Vector2(3400,690))
	world._refresh_room_membership()
	await _wait("RECOVER")
	for tick in 38:
		_expect(foe.sprite.texture != foe.recovery_sheet,label+"no impact pose on an abandoned tell")
		await _frames(1)
	await _close()
