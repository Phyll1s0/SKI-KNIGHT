extends Sprite2D

# The existing idle sprite is at either end. Each strip runs from the
# first turned shoulder to a front view, then mirrors back out.
enum Kind { VAULT, WARDEN, ENGINE, CROWN }
var _soles: Array
var _scale: Vector2
var _vault := false
const VAULT_HEIGHTS := [294.0,297.0,300.0,296.0,296.0]
var _step := 0.0
var _steps: int

func _init(kind: Kind = Kind.VAULT) -> void:
	match kind:
		Kind.VAULT:
			texture = load("res://assets/generated/animation/vault_pivot.webp")
			_soles = [Vector2(321,375),Vector2(313,378),Vector2(323,378),Vector2(305,378),Vector2(302,378)]
			_vault = true
		Kind.WARDEN:
			texture = load("res://assets/generated/animation/warden_turn.webp")
			_soles = [Vector2(252,463),Vector2(254,463),Vector2(255,463),
				Vector2(261,463),Vector2(264,463),Vector2(265,463)]
			_scale = Vector2.ONE*203.0/439.0
		Kind.ENGINE:
			texture = load("res://assets/generated/animation/foundry_turn.webp")
			# The last cell is the counterweight, never a turn.
			_soles = [Vector2(260,433),Vector2(252,433),Vector2(250,433),Vector2(256,432),Vector2(253,430)]
			_scale = Vector2(190.0/334.0,203.0/387.0)
		Kind.CROWN:
			texture = load("res://assets/generated/animation/sceptre_turn.webp")
			_soles = [Vector2(248,420),Vector2(251,420),Vector2(260,420),
				Vector2(256,421),Vector2(256,421),Vector2(258,421)]
			_scale = Vector2(178.0/330.0,163.0/370.0)
	_steps = _soles.size()*2

func _ready() -> void:
	hframes = 3
	vframes = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	use_parent_material = true
	hide()

func direction() -> float:
	return cos(PI*_step/_steps)

func turn(body: Sprite2D, allow: bool, sole: float, delta: float) -> void:
	var target := float(_steps if body.flip_h else 0)
	_step = move_toward(_step,target,60.0*delta) if allow else target
	if _step == target:
		if visible:
			hide()
			body.self_modulate.a = 1.0
		return
	body.self_modulate.a = 0.0
	show()
	var key := clampi(roundi(_step),1,_steps-1)
	var i := mini(key,_steps-key)-1
	frame = i+1 if _vault else i
	flip_h = key*2 > _steps
	scale = Vector2.ONE*134.0/VAULT_HEIGHTS[i] if _vault else _scale
	var pivot: Vector2 = (_soles[i]+get_rect().position)*scale
	position = Vector2(pivot.x if flip_h else -pivot.x,body.get_rect().position.y + sole - pivot.y)
