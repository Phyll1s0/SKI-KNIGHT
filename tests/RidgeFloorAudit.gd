extends Node2D

# Instrument only the snow collider; the input journeys separately exercise
# the rider, props, gates and enemies. Each lane keeps its real world offset.
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Books := [
	preload("res://scripts/patrol/PineBook.gd"),
	preload("res://scripts/patrol/RimeBook.gd"),
	preload("res://scripts/patrol/AbbeyBook.gd"),
	preload("res://scripts/patrol/FaultBook.gd"),
	preload("res://scripts/patrol/LuneBook.gd")]
var running: Array[Dictionary] = []
var chapter := 0
var checked := 0
var lost := 0

func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	set_physics_process(false)
	await _rising_jump()
	await _gallery_landings()
	await _slow_return()
	_build()
	set_physics_process(true)


func _ground(lane: Dictionary) -> StaticBody2D:
	var ground := Hill.snowline(Land.bedrock(lane.ground))
	ground.position = lane.origin
	add_child(ground)
	return ground


func _runner(lane: Dictionary, x: float) -> CharacterBody2D:
	var rider := CharacterBody2D.new()
	var runner := CollisionShape2D.new()
	runner.name = "CollisionShape2D"
	rider.add_child(runner)
	Circuit.prepare_runner(rider)
	rider.floor_stop_on_slope = false
	rider.floor_snap_length = 12
	rider.collision_layer = 0
	rider.position = lane.origin + Land.foot(lane.ground, x) + Vector2.UP * 26
	add_child(rider)
	return rider


# A ski passing up through the seam at the first paper roost must retain
# its approach. Cover the same seam with real stone on either axis.
func _rising_jump() -> void:
	var room: Dictionary = Books[0].new().routes.fir_line
	var bank: PackedVector2Array = Land.tiers(room)[0]
	var roof := StaticBody2D.new()
	preload("res://scripts/systems/SnowCrossing.gd").install_deck(roof, bank, 14, 4)
	add_child(roof)
	var snow := preload("res://scripts/player/SnowContact.gd").new()
	snow.set_shelves([bank], roof.global_transform)
	var foot := Vector2(2059.09521, 866.98743)
	var start := foot + Vector2.UP * 24
	var launch := Vector2(580, -470)
	for barrier in ["clear", "wall", "ceiling"]:
		var stone := StaticBody2D.new()
		if barrier != "clear":
			var shape := CollisionShape2D.new()
			var block := RectangleShape2D.new()
			block.size = Vector2(12, 124) if barrier == "wall" else Vector2(124, 12)
			stone.position = start + (Vector2.RIGHT * 24 if barrier == "wall" else Vector2.UP * 33)
			shape.shape = block
			stone.add_child(shape)
		add_child(stone)
		var probe := _runner(room, start.x)
		probe.position = start
		probe.velocity = launch
		await get_tree().physics_frame
		probe.move_and_slide()
		snow.pass_under_shelf(probe, start, launch)
		var free := probe.velocity.is_equal_approx(launch) and not probe.is_on_wall() and not probe.is_on_floor()
		if (barrier == "clear" and not free) or (barrier == "wall" and not probe.is_on_wall()) \
				or (barrier == "ceiling" and not probe.is_on_ceiling()) or not probe.get_collision_exceptions().is_empty():
			prints("JUMP AT ROOST", barrier, probe.velocity, probe.position)
			lost += 1
		probe.queue_free()
		stone.queue_free()
	roof.queue_free()
	await get_tree().physics_frame


# Real descents over two seams of the bowed gallery, in both directions.
# Descending from the underside, a gap and a disabled collider must stay open.
func _gallery_landings() -> void:
	var room: Dictionary = Books[2].new().routes.fold_closet
	var bank: PackedVector2Array = room.exposure.runs[2]
	var roof := StaticBody2D.new()
	roof.position = room.origin
	preload("res://scripts/systems/SnowCrossing.gd").install_deck(roof, bank, 14, 4)
	add_child(roof)
	var snow := preload("res://scripts/player/SnowContact.gd").new()
	snow.set_shelves([bank], roof.global_transform)
	await get_tree().physics_frame
	for flight in [
		[Vector2(5768.63037, 473.13412), Vector2(768, 680), true],
		[Vector2(6744.13379, 505.53741), Vector2(-580, 468), true],
		[Land.foot(bank, 5800) + Vector2.DOWN * 19, Vector2(380, 425), false],
		[Land.foot(bank, 5800) + Vector2.DOWN * 10, Vector2(0, -550), false],
		[bank[-1] + Vector2(35, -14), Vector2(428, 350), false],
		[Vector2(5768.63037, 473.13412), Vector2(768, 680), false, "disabled"],
	]:
		if flight.size() > 3:
			roof.collision_layer = 0
			await get_tree().physics_frame
		var probe := _runner(room, flight[0].x)
		probe.position = room.origin + flight[0] + Vector2.UP * 24
		probe.velocity = flight[1]
		for i in 6:
			await get_tree().physics_frame
			probe.move_and_slide()
			if not probe.is_on_floor() and probe.velocity.y > 0:
				snow.land_on_shelf(probe, flight[1].x)
			if probe.is_on_floor():
				break
			probe.velocity.y += 980.0 / Engine.physics_ticks_per_second
		if probe.is_on_floor() != flight[2]:
			prints("MISSED GALLERY", flight, probe.position - room.origin)
			lost += 1
		probe.queue_free()
	roof.queue_free()
	await get_tree().physics_frame


# The long crossing can miss the seam depending on the preceding runout.
# Cross the west shoulder from several offsets at walking speed, using the
# player's airborne gravity and the room's original world coordinates.
func _slow_return() -> void:
	var lane: Dictionary = Books[-1].new().routes.split_bark
	var ground := _ground(lane)
	var probes: Array[CharacterBody2D] = []
	for i in 8:
		probes.append(_runner(lane, 12335.0 + i * 0.3))
	for tick in Engine.physics_ticks_per_second * 2:
		await get_tree().physics_frame
		for probe in probes:
			probe.velocity.x = -125.0
			if not probe.is_on_floor():
				probe.velocity.y += 980.0 / Engine.physics_ticks_per_second
			probe.move_and_slide()
	for probe in probes:
		if probe.position.x > 12120 or not probe.is_on_floor():
			print("SNAG split_bark slow return ", probe.position)
			lost += 1
		probe.queue_free()
	ground.queue_free()
	print("SLOW_RETURN ", probes.size(), " snags ", lost)


func _build() -> void:
	var book = Books[chapter].new()
	for lane in book.routes.values():
		var ground := _ground(lane)
		var rider := _runner(lane, 265.0)
		running.append({"rider":rider,"right":lane.width-265,"direction":1,"id":lane.id,"stall":0,"stage":ground,"edge":Land.foot(lane.ground,lane.width-265)})

func _physics_process(dt: float) -> void:
	for i in range(running.size()-1,-1,-1):
		var info:=running[i]
		var skier:=info.rider as CharacterBody2D
		var x0:=skier.position.x
		skier.velocity.x=482 if info.direction==1 else -312
		skier.velocity.y+=980*dt
		skier.move_and_slide()
		var reached:=skier.position.x>=float(info.right) if info.direction==1 else skier.position.x<=265
		info.stall = info.stall+1 if absf(skier.position.x-x0)<0.25 else 0
		var snag: bool=info.stall>16 or skier.position.y-info.stage.position.y>1800
		if snag:
			print("SNAG ",info.id," ",skier.position," dir ",info.direction," normal ",skier.get_floor_normal())
			lost+=1
		elif not reached:
			continue
		checked+=1
		if info.direction==1:
			info.direction=-1
			info.stall=0
			if snag:
				skier.position=info.stage.position+info.edge+Vector2.UP*26
			continue
		info.stage.queue_free()
		skier.queue_free()
		running.remove_at(i)
	if not running.is_empty(): return
	chapter+=1
	print("PROFILE ",chapter," directions ",checked," snags ",lost)
	if chapter==Books.size():
		if lost==0: print("AUDIT_OK")
		get_tree().quit(int(lost!=0))
	else: _build()
