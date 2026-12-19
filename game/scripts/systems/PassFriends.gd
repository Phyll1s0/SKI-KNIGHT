extends Sprite2D

const ATLAS := preload("res://assets/generated/foregrounds/ledger_traders.webp")
const CHIME := preload("res://assets/generated/foregrounds/gallery_chime.webp")
# Boot midpoints and the mitten closest to the bell in each drawing.
const HEELS := [Vector2(193,481),Vector2(555,480),Vector2(954,480),Vector2(1327,480),
	Vector2(217,995),Vector2(597,994),Vector2(963,994),Vector2(1333,994)]
const MITTENS := [Vector2(265,209),Vector2(716,160),Vector2(1058,238),Vector2(1417,146),
	Vector2(139,710),Vector2(452,674),Vector2(862,740),Vector2(1283,660)]
const NAMES := ["小禾", "阿砚"]
const LOCKS := ["boss1_defeated", "boss2_defeated", "boss3_defeated", "final_boss_defeated"]
const LAMPS := preload("res://scripts/systems/ReturnLamp.gd").FLAGS
const LOCK_LINES := [
	["还认得我的歪戳吗？", "岚爪连绳结都没咬坏。", "风停了，信不用压石头了。", "井底那班信，终于没湿。", "你师父的信，我可不替你拆。"],
	["又是左板先钝，没变。", "听见了？头一道锁松了。", "老爷子的杖尖又得补铜了。", "链子一松，我这砧子都震了。", "你师父那副板，底子还好。"],
]
const LIGHT_LINES := [
	["借你袖口擦擦墨。", "昨夜多了一点灯火。", "隔老远，两盏灯在对眼。", "三点灯，像咱仨挤在橇里。", "四户人家托我捎了灯油。", "灯全亮了，夜邮有人接啦。"],
	["伸手烤烤火。", "那盏灯的钩子是我打的。", "两盏灯，都没漏风。", "三盏灯，照得炉边亮堂堂。", "第四盏，比我炉火还暖。", "五盏灯都亮了。手还冷吗？"],
]

var craft := false
var _idle := 0.0
var _height := 1.0
var _nod := 0.0
var _bow: Tween
var _rope: Line2D
var _tug := -1.0
var _pose := -1
var _clapper: Node2D

static func portrait_for(workshop: bool) -> AtlasTexture:
	var face := AtlasTexture.new()
	face.atlas = ATLAS
	face.region = Rect2(0 if workshop else 627, 0, 627, 598)
	face.filter_clip = true
	return face

static func greeting(workshop: bool) -> String:
	var lock := LOCKS.filter(GameManager.has_story_flag).size()
	var lit := LAMPS.filter(GameManager.has_story_flag).size()
	var i := int(workshop)
	return LOCK_LINES[i][lock] + "\n" + LIGHT_LINES[i][lit]

func stand(workshop: bool, on_trail: bool) -> void:
	craft = workshop
	name = "Apprentice" if craft else "Courier"
	texture = ATLAS
	texture_filter = TEXTURE_FILTER_LINEAR
	region_enabled = true
	region_rect = Rect2(167,622,323,626) if craft else Rect2(774,622,315,626)
	region_filter_clip_enabled = true
	centered = false
	offset = Vector2(-150,-620) if craft else Vector2(-158,-618)
	_height = (94.0 if craft else 89.0) / 620.0
	scale = Vector2.ONE * _height
	_idle = 2.1 if craft else 0.0
	set_physics_process(on_trail)
	if not on_trail:
		texture = CHIME
		_height = (94.0 if craft else 89.0) / 464.0
		scale = Vector2.ONE * _height
		_stance(0)

func _stance(frame_id: int) -> void:
	var cell := frame_id + (0 if craft else 4)
	if cell == _pose:
		return
	_pose = cell
	region_rect = Rect2(384 * frame_id, 0 if craft else 512, 384, 512)
	offset = region_rect.position - HEELS[cell]

func pull(bell: Node2D) -> void:
	_clapper = bell
	_tug = 0.0
	if not _rope:
		_rope = Line2D.new()
		_rope.name = "GalleryCord"
		_rope.width = 1.95
		_rope.default_color = Color("#b05736")
		_rope.antialiased = true
		_rope.z_index = -3
		bell.add_child(_rope)
		_rope.show_behind_parent = true

func _take_up(delta: float) -> void:
	_tug += delta
	if _tug >= 1.24:
		_tug = -1.0
		_stance(0)
		_rope.hide()
		return
	var t := _tug - (0.0 if craft else 0.06)
	if t < 0.07 or t >= 1.04: _stance(0)
	elif t < 0.28: _stance(1)
	elif t < 0.53: _stance(2)
	else: _stance(3)
	var pull_in := smoothstep(0.19, 0.38, t) * (1.0 - smoothstep(0.4, 0.65, t))
	scale.y *= 1.0 - 0.06 * pull_in
	rotation += (0.046 if craft else -0.046) * pull_in
	var fist := _clapper.to_local(to_global(MITTENS[_pose] - HEELS[_pose]))
	var line := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		var sag := (1.0 - pull_in) * 20.0 * sin(u * PI)
		line.append(fist.lerp(Vector2(21,-53), u) + Vector2.DOWN * sag)
	_rope.points = line
	_rope.modulate.a = smoothstep(0.04,0.16,t) * (1.0 - smoothstep(0.42,0.53,t))
	_rope.show()

func _physics_process(_delta: float) -> void:
	preload("res://scripts/systems/SnowContact.gd").seat(self, 33, false, 1.0)
	set_physics_process(false)

func acknowledge() -> void:
	if _bow: _bow.kill()
	_bow = create_tween().set_trans(Tween.TRANS_SINE)
	_bow.tween_property(self, "_nod", 1.0, 0.22)
	_bow.tween_property(self, "_nod", 0.0, 0.44)

func _process(delta: float) -> void:
	_idle += delta * 2.4
	scale.y = _height * (1.0 + 0.009 * sin(_idle) - _nod * 0.034)
	rotation = (0.007 * cos(_idle * 0.5) + 0.052 * _nod) * (1 if craft else -1)
	if _tug >= 0:
		_take_up(delta)
