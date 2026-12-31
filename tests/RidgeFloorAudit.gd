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
