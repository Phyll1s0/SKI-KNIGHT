extends Node2D

enum Keeper { LYNX, HERZEN, ORMA, CROWN }
const HOLD := 0.12
const ATLAS := preload("res://assets/generated/animation/keeper_thaw.webp")
const SPLINTERS := preload("res://assets/generated/effects/ice_crack_burst_effect.png")
const NAMES := ["岚爪","赫尔岑","奥尔玛"]
const LINES := ["它嗅到我袖上的药味，爪尖收了一下。","「这步子……她连这个也教你了？」","「别踩那块空板。底下是井。」"]
# Keep the staff, haunches and the engine's rear boot planted between drawings.
const ANCHORS := [
	[Vector2(183,270),Vector2(545,270),Vector2(905,270),Vector2(1267,270)],
	[Vector2(207,652),Vector2(553,652),Vector2(917,652),Vector2(1285,652)],
	[Vector2(170,1022),Vector2(537,1022),Vector2(904,1022),Vector2(1270,1022)],
]
const SIZES := [0.82,0.84,0.79]
const TURN := [[0.46,0.76,1.28],[0.54,0.86,1.39],[0.58,1.05,1.61]]
var kind: Keeper
var _side := 1.0
var _age := 0.0
var _drop := 0.0
var _shell: Sprite2D

static func recognition(keeper: Node2D, who: Keeper) -> void:
	var hud := keeper.get_parent().get_node_or_null("HUD")
	var flag := "recognized_" + str(who)
	if not hud or GameManager.has_story_flag(flag):
		return
	GameManager.set_story_flag(flag)
	hud.show_echo(LINES[who], NAMES[who])

static func release(keeper: CharacterBody2D, who: Keeper) -> void:
	var former := keeper.get_node("Sprite2D") as Sprite2D
	var thaw := new()
	thaw.name = "KeeperThaw"
	thaw.kind = who
	thaw._side = -1.0 if former.flip_h else 1.0
	var rider := keeper.get_parent().get_node_or_null("Player") as Node2D
	if rider and absf(rider.position.x - keeper.position.x) > 22:
		thaw._side = signf(rider.position.x - keeper.position.x)
	var solid := keeper.get_node("CollisionShape2D") as CollisionShape2D
	var soles := solid.position.y + solid.shape.get_rect().end.y
	thaw.position.y = soles
	# The vault and the three halls are flat. A keeper can be struck in mid-air.
	var scene := keeper.get_parent()
	var door := scene.get_node_or_null("VaultReturn" if who == Keeper.LYNX else "CourtReturn") as Node2D
	if door:
		thaw._drop = door.global_position.y - keeper.global_position.y - soles
	thaw._shell = Sprite2D.new()
	var shell := thaw._shell
	shell.texture = former.texture
	shell.hframes = former.hframes
	shell.vframes = former.vframes
	shell.frame = former.frame
	shell.flip_h = former.flip_h
	shell.transform = former.transform
	shell.position.y -= soles
	shell.offset = former.offset
	shell.centered = former.centered
	shell.show_behind_parent = true
	thaw.add_child(shell)

	keeper.velocity = Vector2.ZERO
	keeper.set_physics_process(false)
	keeper.set_process(false)
	keeper.remove_from_group("enemy")
	if keeper.is_in_group(SoundManager.SECOND_PHASE_GROUP):
		keeper.remove_from_group(SoundManager.SECOND_PHASE_GROUP)
	keeper.set_deferred("collision_layer",0)
	keeper.set_deferred("collision_mask",0)
	for area: Area2D in keeper.find_children("*","Area2D",true,false):
		area.set_deferred("monitoring",false)
		area.set_deferred("monitorable",false)
		area.set_deferred("collision_layer",0)
		area.set_deferred("collision_mask",0)
	for child in keeper.get_children():
		if child is CanvasItem: child.hide()
		child.set_deferred("process_mode",Node.PROCESS_MODE_DISABLED)
	keeper.modulate = Color.WHITE
	keeper.z_index = -1 if who == Keeper.CROWN else 0
	keeper.add_child(thaw)
	keeper.queue_redraw()

func _process(delta: float) -> void:
	_age += delta
	var t := _age - HOLD
	if t <= 0: return
	if _shell:
		var peel := smoothstep(0.0,0.34,t)
		_shell.modulate = Color.WHITE.lerp(Color(1.7,2.1,2.4,0), peel)
		if peel >= 1.0:
			_shell.queue_free()
			_shell = null
	queue_redraw()
	if t >= 2.2 or (kind == Keeper.CROWN and t > 0.9):
		set_process(false)

func _draw() -> void:
	var t := _age - HOLD
	if t < 0: return
	var foot := Vector2.DOWN * _drop * pow(smoothstep(0,0.42,t),1.5)
	if kind != Keeper.CROWN:
		var turns: Array = TURN[kind]
		var phase := int(t >= turns[0]) + int(t >= turns[1]) + int(t >= turns[2])
		var anchor: Vector2 = ANCHORS[kind][phase]
		var cell := Rect2(phase*362,kind*362,362,362)
		var warmth := Color(0.7,0.88,1.18).lerp(Color(1.06,1.0,0.945),smoothstep(0.24,1.65,t))
		warmth.a = smoothstep(0.03,0.28,t)
		var dip := sin(PI*smoothstep(turns[1],turns[2]+0.52,t))
		var pose := Vector2(1.0,1.0-dip*0.046) * float(SIZES[kind])
		draw_set_transform(foot, _side*dip*0.04, Vector2(_side,1)*pose)
		draw_texture_rect_region(ATLAS,Rect2(cell.position-anchor,cell.size),cell,warmth)
	if t >= 0.85: return
	var span := 122.0 if kind == Keeper.LYNX else 188.0
	var origin := foot*0.32 + Vector2.UP * span*0.57
	var burst := 0.36 + 0.48 * smoothstep(0,0.24,t)
	draw_set_transform(origin,0,Vector2.ONE * burst)
	draw_texture_rect(SPLINTERS,Rect2(-span,-span*0.82,span*2,span*1.64),false,
			Color(1,1,1,0.85*(1.0-smoothstep(0.06,0.36,t))))
	var patch := Rect2(SPLINTERS.get_size()*Vector2(0.0,0.5), SPLINTERS.get_size()*Vector2(0.23,0.13))
	for i in 22:
		var u := fposmod(i * 0.618, 1.0)
		var v := Vector2.from_angle(PI*(0.93+1.13*u)) * span * (0.9 + (i%5)*0.27)
		var p := origin + v*t + Vector2.DOWN*448*t*t
		if p.y > foot.y: continue
		draw_set_transform(p,u*TAU+t*(4+i%7))
		var size := Vector2(13,6) * (1.0 + (i%4)*0.39)
		draw_texture_rect_region(SPLINTERS,Rect2(-size/2,size),patch,Color(1,1,1,1.0-smoothstep(0.36,0.83,t)))
