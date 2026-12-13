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
	_build()

func _build() -> void:
	var book = Books[chapter].new()
	for lane in book.routes.values():
		var ground := Hill.snowline(Land.bedrock(lane.ground))
		ground.position=lane.origin
		add_child(ground)
		var rider := CharacterBody2D.new()
		var runner := CollisionShape2D.new()
		runner.name="CollisionShape2D"
		rider.add_child(runner)
		Circuit.prepare_runner(rider)
		rider.floor_stop_on_slope=false
		rider.floor_snap_length=12
		rider.collision_layer=0
		rider.position=lane.origin+Land.foot(lane.ground,265)+Vector2.UP*26
		add_child(rider)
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
