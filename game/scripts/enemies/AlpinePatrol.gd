extends CharacterBody2D

signal defeated

const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
# The widest play view is under 1,000 world units. Wake well before entry,
# and allow a committed strike or a return to roost to finish on departure.
const ACTIVE_RADIUS := 1500.0
const RUN_OUT := 2.75

enum Tell { WING, GEODE, SEAL, SPRAY, SHARDS, COLUMN }
const TELLS := preload("res://assets/generated/effects/alpine_tells.webp")
const CUTS := [Rect2(118,32,344,438), Rect2(522,40,492,401), Rect2(1053,5,445,466),
	Rect2(28,566,477,385), Rect2(596,711,349,244), Rect2(1030,489,482,485)]

@export var max_hp := 80
@export var attack_damage := 21
@export var exp_reward := 35
@export var motion_sheet: Texture2D
@export var action_sheet: Texture2D
var gold_min := 4
var gold_max := 7
var hp: int
var _is_dead := false
var age := 0.0
var clock := 0.0
var _awake_left := 0.85 # Settle initial floor contacts even in distant rooms.
var face := -1
var struck := false
var hit_glint := 0.0
var _flinch := 0.0
var _reaction := preload("res://scripts/systems/EnemyAnimationTimeline.gd").Recoil.new()
var _step_pose := 0
var _step_face := -1
var motion := preload("res://scripts/systems/EnemyAnimationTimeline.gd").new()
@onready var sprite: Sprite2D = $Sprite2D
@onready var resting_sheet := sprite.texture
@onready var pose_pages: Array[Texture2D] = [resting_sheet, motion_sheet, action_sheet]
@onready var body: CollisionShape2D = $CollisionShape2D
@onready var rider := _find_skier()

# Some encounters are children of a workshop, not of the map itself.
func _find_skier() -> CharacterBody2D:
	var host := get_parent()
	while host != null:
		var player := host.get_node_or_null("Player") as CharacterBody2D
		if player != null: return player
		host = host.get_parent()
	return null

func _ready() -> void:
	SCALING.apply(self, [&"attack_damage"])
	hp = max_hp
	RULES.register_spawn(self)
	_pose(0.0)

func _physics_process(dt: float) -> void:
	if _is_dead or not is_instance_valid(rider):
		return
	if global_position.distance_squared_to(rider.global_position) <= ACTIVE_RADIUS * ACTIVE_RADIUS:
		_awake_left = RUN_OUT
	elif _awake_left <= 0.0:
		return
	else:
		_awake_left -= dt
	clock += dt
	age += dt
	hit_glint = maxf(0.0, hit_glint - dt)
	_flinch = _reaction.step(dt)
	_act(dt)
	_pose(dt)
	if hit_glint > 0.0:
		sprite.self_modulate = Color(1.65, 1.42, 1.27)
	queue_redraw()

# Burrowing and blink transitions hide the physical body, not just its attack.
func allows_patrol_contact() -> bool:
	return has_solid_body()

func has_solid_body() -> bool:
	return sprite.is_visible_in_tree() and sprite.modulate.a >= 0.5

func _has_target(radius: float) -> bool:
	return global_position.distance_squared_to(rider.global_position) <= radius * radius \
		and not rider._is_dead and not rider.is_traversing_depth() and not rider.aboard_balloon \
		and RULES.can_chase(self, rider, radius) and RULES.share_lane(self, rider)

func _face_rider() -> void:
	if absf(rider.global_position.x - global_position.x) > 2:
		face = 1 if rider.global_position.x > global_position.x else -1

func _hit(label: String, weight := RiderImpact.LIGHT) -> void:
	if struck or not _has_target(480.0): return
	struck = true
	rider.take_damage(attack_damage, global_position, label, weight)

func _floor_below(origin: Vector2, distance: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters2D.create(origin, origin + Vector2.DOWN * distance, 1, [get_rid()])
	var surface := get_world_2d().direct_space_state.intersect_ray(ray)
	if surface.is_empty() or surface.normal.y > -0.60:
		return {}
	return surface

# Follow the current bank in short steps. A ray from high above would
# silently switch to a bridge crossing this trail.
func _snow_line(foot: Vector2, direction: int, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array([foot])
	var here := foot
	for i in steps:
		var ahead := here + Vector2(direction * 9, -13)
		var hit := _floor_below(ahead, 26)
		if hit.is_empty() or absf(hit.position.y - here.y) > 10.0:
			break
		var path := PhysicsRayQueryParameters2D.create(here + Vector2.UP * 8, hit.position + Vector2.UP * 8, 1)
		if not get_world_2d().direct_space_state.intersect_ray(path).is_empty():
			break
		here = hit.position
		points.append(here)
	return points

# Stay on the same snowbank. Probe the entire body, not just its centre:
# a valid floor can still be under a low arch or across a room boundary.
func _blink_site(direction: int, span: float, leash: float) -> Vector2:
	var ground := _floor_below(global_position,96)
	if ground.is_empty(): return Vector2.INF
	var path := _snow_line(ground.position,direction,ceili(span/9.0)+4)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body.shape
	query.collision_mask = 1 | 4
	query.exclude = [get_rid()]
	var room := RULES.get_spawn_room_id(self)
	var home: Vector2 = get_meta("combat_spawn_position")
	var half := body.shape.get_rect().end
	for i in range(path.size()-4,7,-1):
		var y := minf(path[i-3].y,minf(path[i].y,path[i+3].y))
		var at := Vector2(path[i].x,y-half.y-2.0)
		if absf(at.x-home.x) > leash or absf(at.x-rider.global_position.x) < 102: continue
		if not room.is_empty() and not RULES.inside_room(self,room,at): continue
		if RULES.near_shelter(self,at): continue
		query.transform = Transform2D(0,at)
		if get_world_2d().direct_space_state.intersect_shape(query,1).is_empty():
			return at
	return Vector2.INF

# Recheck the advertised site on arrival. A rider, patrol or moving lift
# can cross it during the tell. Never silently substitute a different site.
func _land_blink(point: Vector2) -> bool:
	if not point.is_finite() or absf(point.x - rider.global_position.x) < 102.0:
		return false
	if _floor_below(point, body.shape.get_rect().end.y + 36.0).is_empty():
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body.shape
	query.transform = Transform2D(0, point)
	query.exclude = [get_rid()]
	query.collision_mask = 1 | 4
	if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	global_position = point
	reset_physics_interpolation()
	_face_rider()
	return true

func _blink_glint(t: float, tint: Color) -> void:
	var radius := lerpf(13.0, 5.0, smoothstep(0, 1, t))
	draw_set_transform(Vector2(0,-4), t*PI)
	_effect(Tell.GEODE, Rect2(-radius,-radius,radius*2,radius*2), Color(tint,0.8*t))

func _on_line(points: PackedVector2Array, distance: float) -> Vector2:
	var u := clampf(distance / 9.0, 0.0, points.size() - 1)
	var from := floori(u)
	return points[from].lerp(points[mini(from+1, points.size()-1)], u-from)

# The windup starts on the foot that was carrying the body. Don't carry a
# planted pose across a turn, or stretch the warning / hit clock to fit it.
func _stride(keys: Array) -> int:
	_step_pose = motion.frame_at(keys,motion.stride,1.0,true)
	_step_face = face
	return _step_pose

func _gather(next_pose: int) -> int:
	if age < 0.055 and _step_face == face: return _step_pose
	return next_pose

# Align painted frames about the same physical foot or breast, even when mirrored.
func _paint(frame: int, center_x: float, tint := Color.WHITE) -> void:
	var page := pose_pages[floori(frame / 6.0)]
	if sprite.texture != page: sprite.texture = page
	sprite.frame = frame % 6
	sprite.flip_h = face > 0
	sprite.offset = Vector2((center_x - 256.0) * face, 0.0)
	sprite.self_modulate = tint

func _plant(frame: int, sole: Vector2, scale_factor: float, dt: float, lean: float, load: float, stance := 0.60) -> void:
	_paint(frame, sole.x)
	if dt == 0.0:
		sprite.scale = Vector2.ONE * scale_factor
	motion.sample_ground(self, body)
	motion.plant_on_snow(sprite, body, sole.y, Vector2.ONE * scale_factor,
		lean * face + _flinch, load + 0.28 * absf(_flinch), dt, stance)

func _effect(key: Tell, box: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(TELLS, box, CUTS[key], tint)

func blade_reply() -> int:
	return RiderImpact.Reply.DRIVE if is_in_group("pass_elite") else RiderImpact.Reply.NORMAL


func take_damage(amount: int, source := Vector2.ZERO) -> void:
	if _is_dead: return
	_awake_left = RUN_OUT
	hp -= amount
	if hp > 0:
		hit_glint = 0.074
		var away := signf(global_position.x-source.x) if source != Vector2.ZERO else -float(face)
		_reaction.kick(away, 0.095 if is_in_group("pass_elite") else 0.155)
		_on_hit()
		return
	_is_dead = true
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	queue_redraw()
	GameManager.gain_exp(exp_reward)
	if is_in_group("pass_elite"):
		GameManager.award_keeper_gold(gold_max * 2, get_parent(), global_position)
	else:
		GameManager.drop_gold(randi_range(gold_min, gold_max), get_parent(), global_position)
	GameManager.on_enemy_killed()
	defeated.emit()
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.22)
	fade.tween_callback(queue_free)

func _hover_pose(frame: int, pivot: Vector2, size: float, tilt: float, dt: float, tint := Color.WHITE) -> void:
	_paint(frame, pivot.x, tint)
	sprite.offset.y = 256.0 - pivot.y
	sprite.scale = Vector2.ONE * size
	sprite.rotation = lerp_angle(sprite.rotation, tilt + _flinch, 1.0 - exp(-22.0 * dt))

func _act(_dt: float) -> void:
	pass

func _pose(_dt: float) -> void:
	pass

func _on_hit() -> void:
	pass
