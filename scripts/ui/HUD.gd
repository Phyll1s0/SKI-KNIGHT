extends CanvasLayer

const PINS := preload("res://assets/generated/foregrounds/oath_brooches.webp")
const BRASS := Color("#d5b67c")
const INK := Color("#102131")
var wallet: Label
@onready var hp_bar: Control = $TrailGauge
var use_ambient_snow := true
@onready var _snow: GPUParticles2D = $SnowParticles
var _health := 1.0
var _trail := 1.0
var _hold := 0.0
var _healed_from := 1.0
var _healing := 0.0
var _pulse := 0.0
@onready var respawn: Label = $RespawnLabel
var _player: CharacterBody2D
const Voice := preload("res://scripts/ui/TrailVoice.gd")
var _echo: Voice
var _echo_time := 0.0
var _echo_duration := 0.0
var _waiting: Array[Dictionary] = []
@onready var dialogue := preload("res://scripts/ui/TrailTalk.gd").new()

func _ready() -> void:
	add_child(dialogue)
	add_child(preload("res://scripts/ui/FieldKit.gd").new())
	var pack_layer := CanvasLayer.new()
	pack_layer.name = "PackLayer"
	pack_layer.layer = $PauseLayer.layer + 1
	add_child(pack_layer)
	pack_layer.add_child(preload("res://scripts/ui/Backpack.gd").new())
	GameManager.evolved.connect(_learn_turn)
	hp_bar.draw.connect(_draw_gauge)
	var coin := preload("res://scripts/systems/TrailHardware.gd").new()
	coin.part = coin.Part.COIN
	coin.position = Vector2(28,71)
	hp_bar.add_child(coin)

	wallet = Label.new()
	wallet.position = Vector2(47,56)
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_theme_font_override("font",SceneManager.get_ui_font())
	wallet.add_theme_font_size_override("font_size",19)
	wallet.add_theme_color_override("font_color",Color("#ffe3a5"))
	wallet.add_theme_color_override("font_outline_color",INK)
	wallet.add_theme_constant_override("outline_size",5)
	wallet.text = str(GameManager.gold)
	GameManager.gold_changed.connect(_update_gold)
	hp_bar.add_child(wallet)
	GameManager.hp_changed.connect(_on_hp_changed)
	GameManager.room_changed.connect(_on_map_room_changed)
	_on_hp_changed(GameManager.player_hp, GameManager.player_max_hp)
	_trail = _health
	_find_player.call_deferred()

func _update_gold(amount: int) -> void:
	wallet.text = str(amount)

func _learn_turn(count: int) -> void:
	if get_tree().current_scene != get_parent() or GameManager.current_room_id not in [
		"star_vault", "wind_chapel", "chain_crucible"]:
		return
	var skill: int = SkillManager.KEEPER_TURNS[count - 1]
	var move := NotificationManager.get_skill_description(skill)
	preload("res://scripts/ui/GearReveal.gd").on_departure(_player, EquipmentManager.Slot.SNOWBOARD, move.name, move.desc)

# Finish the current encounter instead of playing its wind-up over the thaw.
func keeper_farewell(line: String, title: String, true_name := "") -> void:
	replace_echo(line, title, true_name)

# Repeated inspections can turn a page while the previous one is still
# visible. Never discard dialogue from another speaker in the same room.
func replace_echo(line: String, title: String, true_name := "") -> void:
	var latest := {"title": title, "line": line, "true_name": true_name}
	var turn := _waiting.size()
	for i in range(_waiting.size() - 1, -1, -1):
		if _waiting[i].title == title:
			turn = i
			_waiting.remove_at(i)
	if _echo and _echo.speaker.text == title:
		_waiting.push_front(latest)
		_next_echo()
	else:
		_waiting.insert(turn, latest)
		if not _echo:
			_next_echo()

# The echo belongs to this slope, not the global inventory or the modal dialogue.
func show_echo(line: String, title := "", true_name := "") -> void:
	if line.strip_edges().is_empty():
		return
	var words := {"title": title, "line": line, "true_name": true_name}
	if not _waiting.is_empty() and _waiting.back() == words:
		return
	if _echo and _waiting.is_empty() and _echo.line.text == line and _echo.speaker.text == title:
		return
	_waiting.append(words)
	if not _echo:
		_next_echo()

func _next_echo() -> void:
	if _waiting.is_empty():
		_finish_echo()
		return
	if not _echo:
		_echo = Voice.new()
		_echo.name = "Echo"
		add_child(_echo)
		move_child(_echo, 0)
		_echo.add_to_group("story_echo")
	var words: Dictionary = _waiting.pop_front()
	_echo.write(words.title, words.line, true, words.true_name)
	_echo_duration = clampf(2.4 + words.line.length() * 0.11, 3.8, 7.2)
	_echo_time = 0.0
	_echo.hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _echo:
		_echo.hide()

func _finish_echo() -> void:
	_waiting.clear()
	if _echo:
		_echo.hide()
		_echo.remove_from_group("story_echo")
		_echo.queue_free()
		remove_child(_echo)
		_echo = null

func _advance_echo(delta: float) -> void:
	if GameManager.player_hp <= 0 or SceneManager.is_transitioning() or get_tree().has_group("victory_sequence"):
		_finish_echo()
		return
	if _echo_time >= _echo_duration:
		_next_echo()
		return
	_echo.visible = not SceneManager.is_world_input_blocked() and not NotificationManager.is_busy() \
		and not get_tree().has_group("local_dialogue")
	if _echo.visible:
		_echo_time += delta
		var alpha := smoothstep(0, 0.38, _echo_time) * smoothstep(0, 0.72, _echo_duration - _echo_time)
		_echo.illuminate(alpha, _echo_time / _echo_duration)

func _find_player() -> void:
	_player = get_parent().get_node_or_null("Player") as CharacterBody2D
	if _player == null:
		return
	# A menu may interrupt a line; walking through the door ends it.
	_player.passage_covered.connect(_finish_echo)
	_player.respawn_countdown.connect(_on_respawn_countdown)
	_player.respawned.connect(func(): respawn.text = "")

func _process(delta: float) -> void:
	if _echo:
		_advance_echo(delta)
	_snow.emitting = use_ambient_snow and _snow.visible and TrailOptions.values.snow
	if not is_instance_valid(_player):
		return
	_hold = maxf(_hold-delta,0.0)
	_healing = maxf(0,_healing-delta)
	_pulse = fmod(_pulse+delta,1.05)
	if _hold <= 0:
		_trail = move_toward(_trail,_health,delta*0.65)
	hp_bar.queue_redraw()

func _on_hp_changed(current: int, maximum: int) -> void:
	var next := clampf(float(current)/maxi(1,maximum),0,1)
	if next < _health:
		_hold = 0.32
		_healing = 0.0
	elif next > _health:
		_healed_from = _health
		_healing = 0.48
		_trail = maxf(next,_trail)
	_health = next
	hp_bar.queue_redraw()

# A shared bevel keeps the glass inset in its brass channel, even at one HP.
func _band(x: float, y: float, length: float, h: float, color: Color) -> void:
	if length < 0.1: return
	var b := minf(h*0.48,length*0.32)
	var shape := PackedVector2Array([Vector2(x,y),Vector2(x+length-b,y),Vector2(x+length,y+h/2),
		Vector2(x+length-b,y+h),Vector2(x,y+h)])
	hp_bar.draw_polygon(shape,PackedColorArray([color.lightened(0.12),color,color.darkened(0.18),
		color.darkened(0.48),color.darkened(0.36)]))

func _jewel(at: Vector2, radius: float, fill: Color) -> void:
	for scale in [1.0,0.78,0.50]:
		var r: float = radius*scale
		var points := PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r*0.72,
			at+Vector2.DOWN*r,at+Vector2.LEFT*r*0.72])
		hp_bar.draw_colored_polygon(points,BRASS if scale==1.0 else (INK if scale>0.6 else fill))

func _draw_gauge() -> void:
	var beat := pow(maxf(0,sin(_pulse*TAU/1.05)),3) if _health>0 and _health<=0.25 else 0.0
	var life := Color("#ed4852").lerp(Color("#ff9860"),beat)
	var brass := BRASS.lerp(Color("#ff8057"),beat)
	const X := 43
	const LENGTH := 223
	_band(24,6,263,26,Color("#091221"))
	_band(24,8,260,22,brass)
	_band(24,10,256,18,INK)
	_band(X,12,LENGTH*_trail,14,Color("#ffbe75"))
	_band(X,12,LENGTH*_health,14,life)
	_band(X,13,LENGTH*_health,2,Color("#ffb392"))
	if _healing>0:
		_band(X+LENGTH*_healed_from,12,LENGTH*(_health-_healed_from),14,Color("#9bffdc",_healing/0.48))
	for i in range(1,5):
		var x := X+LENGTH*(i/5.0)
		hp_bar.draw_line(Vector2(x,11),Vector2(x-4,27),Color("#190f24bc"),2,true)
		hp_bar.draw_line(Vector2(x,11),Vector2(x-1,15),BRASS,1.6,true)
	_jewel(Vector2(275,19),8,life)
	_band(28,31,211,11,INK)
	if is_instance_valid(_player):
		var flow: float = _player.get_snowflow_ratio()
		var reserve: float = _player.edge_time / _player.edge_window()
		var tint := Color("#ffd385") if flow >= SnowOathManager.get_snowflow_tier_two_ratio() else Color("#83e4f6")
		_band(X,33,191*flow,7,tint)
		for threshold in [SnowOathManager.get_snowflow_tier_one_ratio(),SnowOathManager.get_snowflow_tier_two_ratio()]:
			var x: float = X+191*threshold
			hp_bar.draw_line(Vector2(x,32),Vector2(x,41),BRASS,1.5,true)
		if reserve > 0:
			_band(X,43,191*reserve,3,Color("#ffce74"))
		if GameManager.has_ice_blade:
			var ready := clampf(1.0-_player._skill_timer/maxf(_player.ice_blade_cooldown,0.01),0,1)
			var at := Vector2(254,42)
			hp_bar.draw_circle(at,14,INK,true,-1,true)
			hp_bar.draw_arc(at,13,-PI/2,TAU*ready-PI/2,32,BRASS,1.8,true)
			_pin(0,1,at,23,Color.WHITE if ready>=1 else Color("#677789"))
			if TrailOptions.values.input_hints:
				var key := KeybindManager.get_prompt_text("skill")
				var pos := at + Vector2(21,6)
				var font := SceneManager.get_ui_font()
				hp_bar.draw_string_outline(font,pos,key,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,INK)
				hp_bar.draw_string(font,pos,key,HORIZONTAL_ALIGNMENT_LEFT,-1,16,BRASS)
	var heart := Vector2(28,26)
	hp_bar.draw_circle(heart,26,INK,true,-1,true)
	hp_bar.draw_arc(heart,25,0,TAU,48,brass,1.6,true)
	_pin(2,0,heart,46+3*beat,Color.WHITE)

func _pin(col: int, row: int, center: Vector2, size: float, tint: Color) -> void:
	var cell := PINS.get_size()/3.0
	hp_bar.draw_texture_rect_region(PINS,Rect2(center-Vector2.ONE*size/2,Vector2.ONE*size),
		Rect2(Vector2(col,row)*cell,cell),tint)

func _on_respawn_countdown(seconds_left: int) -> void:
	respawn.text = "复苏  %d" % seconds_left

func _on_map_room_changed(path: String, id: String, _title: String) -> void:
	var map := get_parent()
	if is_instance_valid(map) and map.scene_file_path == path and map.has_node("RescuePassage") and use_ambient_snow:
		_snow.visible = not id.begins_with("rescue_") and id not in ["snow_shed","spillway_turn","inspection_walk","buried_river","drumhouse"]
