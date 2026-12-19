extends Node2D

# Keeper introductions leave a brief impression in the room, not a permanent
# attachment to a moving combatant. The story fade pauses it with the world.
enum Kind { TRACK, LOCK, LINKS, CROWN }
const ART := preload("res://assets/generated/effects/keeper_imprints.webp")
const NAMES := ["NarrativeScratchMarks","NarrativeGateSeal","NarrativeChains","NarrativeCrownRift"]
const PATCH := [Rect2(60,144,630,270), Rect2(900,5,506,486),
	Rect2(12,649,736,235), Rect2(826,524,658,448)]
const LIFE := 0.96

var kind: Kind
var facing := 1.0
var age := 0.0

static func place(keeper: Node2D, id: Kind, offset: Vector2, side := 1.0) -> void:
	if keeper.has_node(NAMES[id]): return
	var mark := new()
	mark.name = NAMES[id]
	mark.kind = id
	mark.facing = side
	mark.top_level = true
	mark.z_index = 2
	keeper.add_child(mark)
	mark.global_position = keeper.global_position + offset

func _process(delta: float) -> void:
	age += delta
	if age >= LIFE:
		queue_free()
		return
	modulate.a = smoothstep(0.0,0.07,age) * (1.0 - smoothstep(0.37,LIFE,age))
	queue_redraw()

func _draw() -> void:
	var src: Rect2 = PATCH[kind]
	var press := ease(clampf(age/0.29,0.0,1.0),0.45)
	var thaw := smoothstep(0.24,LIFE,age)
	match kind:
		Kind.TRACK:
			var length := 86.0*press
			src.size.x *= press
			draw_set_transform(Vector2.ZERO,0.0,Vector2(facing,1))
			draw_texture_rect_region(ART,Rect2(-26,-8,length,20),src)
		Kind.LOCK:
			draw_set_transform(Vector2(0,-16*thaw), (press-1.0)*0.52+thaw*0.15, Vector2.ONE*(0.58+0.42*press))
			draw_texture_rect_region(ART,Rect2(-39,-39,78,78),src)
		Kind.LINKS:
			src.size.x *= 0.5
			# Separate at the snapped link and settle on the same snow line.
			var bounce := sin(PI * press)
			for side in [-1,1]:
				var anchor := Vector2(side * (62.0 + 44.0 * press), -16.0 * bounce)
				draw_set_transform(anchor, -side * 0.14 * bounce)
				draw_texture_rect_region(ART,Rect2(-63,-25,126,50),src)
				src.position.x += src.size.x
		Kind.CROWN:
			draw_set_transform(Vector2(0,12*(1.0-press)-15*thaw),0,Vector2.ONE*(0.77+0.23*press))
			draw_texture_rect_region(ART,Rect2(-49,-33,98,66),src)
