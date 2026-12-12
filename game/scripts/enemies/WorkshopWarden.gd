extends "res://scripts/enemies/SnowmanSoldier.gd"

signal defeated

const BURST := preload("res://assets/generated/effects/ice_crack_burst_effect.png")
const COLORS := [Color("#ffb17a"),Color("#70fbff"),Color("#ecafff")]
const CAST := 0.70
const DELAY := 0.16
const RADIUS := 52.0
var style := 0
var cooldown := 0.0
var casting := false
var elapsed := 0.0
var struck := false
# Local floor x and scheduled impact time. Never home after the windup begins.
var beats: Array[Vector2] = []

func _ready() -> void:
	scale = Vector2.ONE * 1.32
	super()
	sprite.self_modulate = [Color("#ffb494"),Color("#a2ffff"),Color("#d1b1ff")][style]

func _physics_process(delta: float) -> void:
	cooldown = maxf(0,cooldown-delta)
	super(delta)
	if not casting: return
	if state not in [State.ATTACK_WINDUP,State.ATTACK_ACTIVE,State.ATTACK_RECOVERY] or not is_instance_valid(_player) or not _COMBAT_RULES.can_chase(self,_player,patrol_range):
		_cancel()
		return
	elapsed += delta
	for beat in beats:
		if struck or elapsed<beat.y or elapsed>=beat.y+0.12: continue
		var offset: Vector2 = _player.global_position - get_parent().to_global(Vector2(beat.x,585))
		if absf(offset.x)<=RADIUS and offset.y>=-76 and offset.y<=5:
			struck = true
			_player.take_damage(attack_damage,global_position,["红翼逐风","炉心裂冰","合星落霜"][style])
	queue_redraw()

func _do_chase(delta: float) -> void:
	if cooldown<=0 and _attack_timer<=0 and is_instance_valid(_player) and is_on_floor() and _COMBAT_RULES.can_chase(self,_player,patrol_range):
		var distance := absf(_player.global_position.x-global_position.x)
		if distance>=115 and distance<=395:
			_begin_cast()
			return
	super(delta)

func _begin_cast() -> void:
	_start_attack()
	_telegraph.hide_warning()
	casting = true
	cooldown = 3.6
	elapsed = 0
	struck = false
	_attack_action_timer = CAST
	beats.clear()
	var aim: float = get_parent().to_local(_player.global_position).x
	for i in 5:
		var x := aim + (i-2)*94*_facing_dir
		var tick := i
		if style==1:
			tick = absi(i-2)*2
		elif style==2:
			tick = (2-absi(i-2))*2
		if x>=1865 and x<=3495:
			beats.append(Vector2(x,CAST+0.08+DELAY*tick))

func _do_attack_windup(delta: float) -> void:
	if not casting:
		super(delta)
		return
	velocity.x = 0
	_gather_step(elapsed,CAST)
	_attack_action_timer -= delta
	if _attack_action_timer<=0:
		state = State.ATTACK_ACTIVE
		_attack_action_timer = slash_active
		SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)

func _do_attack_active(delta: float) -> void:
	if not casting:
		super(delta)
		return
	_ANIMATION_TIMELINE.apply(sprite,[14,15,16,17,18,19,3],slash_active-_attack_action_timer,slash_active)
	_attack_action_timer -= delta
	if _attack_action_timer<=0:
		state = State.ATTACK_RECOVERY
		_attack_action_timer = 1.06
		_attack_timer = 1.35

func _do_attack_recovery(delta: float) -> void:
	if not casting:
		super(delta)
		return
	velocity.x = move_toward(velocity.x,0,650*delta)
	_ANIMATION_TIMELINE.apply(sprite,[3,21,22,23,24,25,26,27,28,0,0],1.06-_attack_action_timer,1.06)
	_attack_action_timer -= delta
	if _attack_action_timer<=0:
		state = State.CHASE
		_cancel()

func _cancel() -> void:
	casting = false
	if state in [State.ATTACK_WINDUP,State.ATTACK_ACTIVE,State.ATTACK_RECOVERY]:
		state = State.PATROL
	queue_redraw()

func _die() -> void:
	_cancel()
	super()
	defeated.emit()

func _draw() -> void:
	if not casting: return
	draw_set_transform(-position/scale,0,Vector2.ONE/scale)
	var tint: Color = COLORS[style]
	for beat in beats:
		var age := elapsed-beat.y
		var foot := Vector2(beat.x,585)
		if age<0:
			var w := smoothstep(-0.74,0,age)
			draw_line(foot-Vector2(RADIUS,2),foot+Vector2(RADIUS,-2),Color("#1a223c"),7,true)
			draw_line(foot-Vector2(RADIUS,2),foot+Vector2(RADIUS,-2),Color(tint,0.45+w*0.55),4,true)
			for side in [-1,1]:
				var at := foot+Vector2(side*(1-w)*RADIUS,-5)
				draw_line(at,at+Vector2.UP*(6+w*16),tint,3,true)
		elif age<0.32:
			var height := 86+38*smoothstep(0,0.14,age)
			draw_texture_rect(BURST,Rect2(foot-Vector2(82,height-10),Vector2(164,height)),false,Color(tint,1-smoothstep(0.12,0.32,age)))
