extends CanvasLayer

const PINS := preload("res://assets/generated/foregrounds/oath_brooches.webp")
const BRASS := Color("#d5b67c")
const INK := Color("#102131")
const COURTS := {"star_vault":"IceLynxBoss","wind_chapel":"FrozenGuardBoss",
	"chain_crucible":"AvalancheGiantBoss","crown_sanctum":"SnowKingBoss"}
var _keeper: Node
var _keeper_trail := 1.0
@onready var hp_bar: Control = $TrailGauge
var _health := 1.0
var _trail := 1.0
var _hold := 0.0
@onready var respawn: Label = $RespawnLabel
var _player: CharacterBody2D

func _ready() -> void:
	hp_bar.draw.connect(_draw_gauge)
	GameManager.hp_changed.connect(_on_hp_changed)
	GameManager.room_changed.connect(_on_map_room_changed)
	_on_hp_changed(GameManager.player_hp, GameManager.player_max_hp)
	_trail = _health
	_find_player.call_deferred()

func _find_player() -> void:
	_player = get_parent().get_node_or_null("Player") as CharacterBody2D
	if _player == null:
		return
	_player.respawn_countdown.connect(_on_respawn_countdown)
	_player.respawned.connect(func(): respawn.text = "")

func _process(delta: float) -> void:
	$SnowParticles.emitting = TrailOptions.values.snow
	if not is_instance_valid(_player):
		return
	_hold = maxf(_hold-delta,0.0)
	if _hold <= 0:
		_trail = move_toward(_trail,_health,delta*0.65)
	if is_instance_valid(_keeper):
		var remaining := float(_keeper.hp)/maxi(1,_keeper.max_hp)
		_keeper_trail = maxf(remaining,_keeper_trail-delta*0.24)
	hp_bar.queue_redraw()

func _on_hp_changed(current: int, maximum: int) -> void:
	var next := clampf(float(current)/maxi(1,maximum),0,1)
	if next < _health: _hold = 0.26
	else: _trail = next
	_health = next
	hp_bar.queue_redraw()

func _band(x: float, y: float, length: float, h: float, color: Color) -> void:
	if length < 0.5: return
	var bevel := minf(h*0.8,length*0.5)
	var shape := PackedVector2Array([Vector2(x,y),Vector2(x+length,y),
		Vector2(x+length-bevel,y+h),Vector2(x,y+h)])
	var shade := color.darkened(0.34)
	hp_bar.draw_polygon(shape,PackedColorArray([color,color,shade,shade]))

func _draw_gauge() -> void:
	_band(23,10,196,17,INK)
	_band(23,11,194,15,BRASS)
	_band(23,12,191,13,INK)
	_band(32,14,178*_trail,9,Color("#ffd693"))
	_band(32,14,178*_health,9,Color("#f65a53"))
	_band(32,14,178*_health,1,Color("#ffbd93"))
	_band(26,28,158,9,INK)
	if is_instance_valid(_player):
		var flow: float = _player.get_snowflow_ratio()
		var reserve: float = _player.edge_time / _player.edge_window()
		var tint := Color("#ffd385") if flow >= SnowOathManager.get_snowflow_tier_two_ratio() else Color("#83e4f6")
		_band(32,30,148*flow,5,tint)
		for threshold in [SnowOathManager.get_snowflow_tier_one_ratio(),SnowOathManager.get_snowflow_tier_two_ratio()]:
			var x: float = 32+148*threshold
			hp_bar.draw_line(Vector2(x,29),Vector2(x,36),BRASS,1.5,true)
		if reserve > 0:
			_band(32,38,148*reserve,3,Color("#ffce74"))
		if GameManager.has_ice_blade:
			var ready := clampf(1.0-_player._skill_timer/maxf(_player.ice_blade_cooldown,0.01),0,1)
			var at := Vector2(202,36)
			hp_bar.draw_circle(at,13,INK,true,-1,true)
			hp_bar.draw_arc(at,12,-PI/2,TAU*ready-PI/2,32,BRASS,1.8,true)
			_pin(0,1,at,20,Color.WHITE if ready>=1 else Color("#677789"))
	_pin(2,0,Vector2(21,23),42,Color.WHITE)
	if is_instance_valid(_keeper) and not _keeper._is_dead and not _keeper._narrative_intro_active:
		_draw_keeper()

func _draw_keeper() -> void:
	var remaining := clampf(float(_keeper.hp)/maxi(1,_keeper.max_hp),0,1)
	var ember := Color("#ff8c65") if _keeper._phase2 else Color("#ace2ed")
	var viewport := hp_bar.get_viewport_rect().size
	var half := minf(208,viewport.x*0.18)
	var center := Vector2(viewport.x*0.5,35)-hp_bar.position
	var span := Vector2(half,0)
	for side in [-1,1]:
		var end: Vector2 = center + span*side
		hp_bar.draw_line(end,center,INK,11,true)
		hp_bar.draw_line(end+Vector2.UP*5,center+Vector2.UP*5,BRASS,1.4,true)
		hp_bar.draw_line(center,end.lerp(center,1.0-_keeper_trail),BRASS,5,true)
		hp_bar.draw_line(center,end.lerp(center,1.0-remaining),ember,5,true)
		hp_bar.draw_line(end+Vector2(-3*side,6),end+Vector2(3*side,-6),BRASS,2,true)
	for radius in [10,8,4]:
		var r := float(radius)
		var diamond := PackedVector2Array([center+Vector2.UP*r,center+Vector2.RIGHT*r*0.72,
			center+Vector2.DOWN*r,center+Vector2.LEFT*r*0.72])
		hp_bar.draw_colored_polygon(diamond,BRASS if radius==10 else (INK if radius==8 else ember))

func _pin(col: int, row: int, center: Vector2, size: float, tint: Color) -> void:
	var cell := PINS.get_size()/3.0
	hp_bar.draw_texture_rect_region(PINS,Rect2(center-Vector2.ONE*size/2,Vector2.ONE*size),
		Rect2(Vector2(col,row)*cell,cell),tint)

func _on_respawn_countdown(seconds_left: int) -> void:
	respawn.text = "复苏  %d" % seconds_left

func _on_map_room_changed(path: String, id: String, _title: String) -> void:
	var map := get_parent()
	if map.scene_file_path == path:
		_keeper = map.get_node_or_null(COURTS[id]) if COURTS.has(id) else null
		_keeper_trail = 1.0
	if is_instance_valid(map) and map.scene_file_path == path and map.has_node("RescuePassage"):
		$SnowParticles.visible = not id.begins_with("rescue_") and id not in ["snow_shed","spillway_turn","inspection_walk","buried_river","drumhouse"]
