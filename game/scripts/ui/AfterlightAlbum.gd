extends CanvasLayer

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Plate := preload("res://scripts/systems/GlassPlate.gd")
const Print := preload("res://scripts/patrol/Afterlight.gd")
const Art := Print.Art
const TITLES := ["倒着盖的邮戳", "逆行的吊篮", "背风的一面", "空出的一席", "月背"]
const PLACES := ["朝日投递台", "绞盘暗室", "回风轮室", "炉心厅", "失焦镜室"]
const LEAVES := ["一", "二", "三", "四", "五"]
# Left bit of the pair is the object, right bit is the old negative.
# Neither page awards its counterpart. Either order can start a memory.
const NOTES := [
	[
		"晨光刚好照到投递台。\n该把相机从邮袋里取出来了。",
		"信封背面，红印缺了小小一角。\n暗仓里那枚旧戳也缺一角吗？",
		"木柄短得握不住。\n是谁把它放在了小孩够得着的地方？",
		"我把缺口对上了。那年我坐在邮袋上，\n替师父给每一封回信盖了戳。"
	], [
		"吊篮从冰壁那头升上来。\n隔着霜，篮底有什么在动。",
		"手套破了个洞，小指露在外面。\n红绳往下，一直垂进灯芯井。",
		"绳结只有我的小指那么大。\n放在掌心，手却自己攥紧了。",
		"我把小指伸进绳圈。还合适。\n师父说，睡着了也能牵住我。"
	], [
		"风轮转得正快。\n背风处却能听见孩子长长的呼吸。",
		"杖尖的雪全吹去了帆后。\n收起来的帆上，会不会还剩点什么？",
		"带子一头冻得发硬，另一头软软的。\n风是从哪边来的呢？",
		"白胡子那头结满了冰。\n我这头的风带，整夜贴着脸都没凉。"
	], [
		"炉边还空着一个座位。\n矮得要垫上两只邮袋才够得着桌面。",
		"我想把杯底的小名带回去。\n配重窖里，或许还有一张拓纸。",
		"拓纸背面，有一圈浅浅的水印。\n小得只够装一口水。",
		"我把拓纸卷起来，刚好一只小杯。\n小时候，师父拿它给我量过药。"
	], [
		"镜室的月光落在雪上。\n镜头再往下低一点，就能照到人了。",
		"相纸右下角有两只手。\n背带从指缝里滑下去，断在画外。",
		"扣眼磨亮了两个，相隔一掌宽。\n谁也用过这架相机？",
		"长一格给师父，短一格给我。\n那天她弯下腰，和我一起按了快门。"
	],
]

var slots := PackedInt32Array()
var index := -1
var photo: TextureRect
var gift: TextureRect
var words: Label
var _camera: TextureRect
var _hanger: TextureRect
var _negative_title: Label
var _item_title: Label
var _negative_site: Label
var _item_site: Label
var _margin: Label
var _tabs: Array[Button] = []
var _stick_down := false
var _owns_pause := false


static func snapshot() -> PackedInt32Array:
	var result := PackedInt32Array()
	for i in Art.FLAGS.size():
		var film := int(StoryLogManager.is_read(Plate.TRAIL[i]))
		var find := int(Art.complete(Art.FLAGS[i]))
		result.append(film + 2 * find)
	return result


func _ready() -> void:
	hide()
	layer = 209
	process_mode = Node.PROCESS_MODE_ALWAYS
	var host := Control.new()
	add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var leaf := Control.new()
	host.add_child(leaf)
	Book.bind(host, leaf)
	_negative_title = Book.title(leaf, "", Rect2(84, 75, 502, 72), 39)
	_item_title = Book.title(leaf, "", Rect2(694, 75, 500, 72), 39)
	var paper := Control.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leaf.add_child(paper)
	paper.position = Vector2(83, 158)
	paper.size = Vector2(506, 293)
	paper.pivot_offset = paper.size * 0.5
	paper.rotation = -0.019
	paper.draw.connect(_paper.bind(paper))
	photo = Book.image(paper, null, Rect2(11, 10, 484, 222))
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var camera := Plate.icon()
	camera.region = Plate.CAMERA
	_camera = Book.image(paper, camera, Rect2(175, 36, 156, 174))
	_camera.modulate = Color("#795c45af")
	_negative_site = Book.label(paper, "", Rect2(20, 233, 466, 53), 24, Color("#503222"), HORIZONTAL_ALIGNMENT_CENTER)
	gift = Book.image(leaf, null, Rect2(807, 149, 274, 193))
	_hanger = Book.image(leaf, Book.emblem(Book.QUILL), Rect2(868, 174, 152, 135))
	_hanger.modulate = Color("#d7b48c87")
	_item_site = Book.label(leaf, "", Rect2(704, 347, 483, 44), 22, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	Book.band(leaf, 405, 774, 1113)
	words = Book.paragraph(leaf, Rect2(704, 417, 481, 106), 24, Book.INK.IVORY, 3)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in LEAVES.size():
		var tab := _button(leaf, LEAVES[i], Rect2(110 + 93 * i, 488, 80, 58), select.bind(i))
		tab.tooltip_text = PLACES[i]
		_tabs.append(tab)
	_margin = Book.label(leaf, "", Rect2(76, 563, 519, 52), 21, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_button(leaf, "上一张", Rect2(714, 555, 143, 61), turn.bind(-1))
	_button(leaf, "收起", Rect2(873, 555, 143, 61), close)
	_button(leaf, "下一张", Rect2(1032, 555, 143, 61), turn.bind(1))


func _paper(canvas: Control) -> void:
	canvas.draw_rect(Rect2(3, 6, 506, 293), Color("#020a0f99"))
	canvas.draw_rect(Rect2(0, 0, 506, 293), Color("#e8d5af"))
	canvas.draw_rect(Rect2(11, 10, 484, 222), Color("#c3ba9d"))
	for corner in [Vector2(0, 0), Vector2(506, 293)]:
		var direction := 1.0 if corner.x == 0 else -1.0
		var points := PackedVector2Array([corner, corner + Vector2.RIGHT * 31 * direction,
				corner + Vector2.DOWN * 31 * direction])
		canvas.draw_colored_polygon(points, Color("#936239"))


func _button(leaf: Control, text: String, box: Rect2, action: Callable) -> Button:
	var key := Book.button(leaf, text, box, action)
	key.focus_mode = Control.FOCUS_NONE
	key.add_theme_font_size_override("font_size", 24)
	return key


func open(states: PackedInt32Array) -> void:
	if visible or get_tree().paused or states.size() != LEAVES.size() or states.count(0) == states.size():
		return
	slots = states.duplicate()
	if index < 0:
		for state in [3, 2, 1]:
			index = slots.find(state)
			if index >= 0:
				break
	_stick_down = false
	select(index)
	_owns_pause = true
	get_tree().paused = true
	show()


# Keep the rack, voices and pair count tied to completed finds. A loose
# slip can still repeat the last cue heard on the mountain in either order.
func _return_cue() -> String:
	var key: String = Art.FLAGS[index]
	if GameManager.has_story_flag(key + "_set"):
		return Print.JOBS[index].set
	if GameManager.has_story_flag(key + "_found"):
		return Print.JOBS[index].found
	return ""


func select(page: int) -> void:
	index = posmod(page, slots.size())
	var state := slots[index]
	var has_photo := (state & 1) != 0
	var has_item := (state & 2) != 0
	Book.INK.set_title(_negative_title, TITLES[index] if has_photo else "空相纸")
	photo.texture = Plate.view_for(Plate.TRAIL[index]) if has_photo else null
	gift.texture = Art.icon(Art.FLAGS[index]) if has_item else null
	_camera.visible = not has_photo
	_hanger.visible = not has_item
	_negative_site.text = ("拍于" if has_photo else "相机在") + PLACES[index]
	var cue := "" if has_item else _return_cue()
	if cue.is_empty():
		Book.INK.set_title(_item_title, Art.TITLES[index] if has_item else "空着的纸夹")
		_item_site.text = ("带回自" if has_item else "去看看") + Art.ROOMS[index]
		words.text = NOTES[index][state]
	else:
		Book.INK.set_title(_item_title, "夹签上的字")
		_item_site.text = "回到" + Art.ROOMS[index]
		words.text = cue.replace("。", "。\n").strip_edges()
	for i in _tabs.size():
		_tabs[i].modulate = Color.WHITE if index == i else Color("#9eb2bb")
		_tabs[i].add_theme_color_override("font_color", Book.INK.GOLD if index == i else Book.INK.IVORY)
	var pairs := slots.count(3)
	_margin.text = "晒片架    %d / 5    相纸与旧物" % pairs
	if pairs == 5:
		_margin.text = "孩子把最后一只夹子夹在了我的袖口。"


func turn(direction: int) -> void:
	if visible:
		select(index + direction)


func close() -> void:
	if _owns_pause:
		hide()
		_owns_pause = false
		get_tree().paused = false


func _exit_tree() -> void:
	close()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		if absf(event.axis_value) < 0.3:
			_stick_down = false
		elif absf(event.axis_value) > 0.65 and not _stick_down:
			turn(1 if event.axis_value > 0.0 else -1)
			_stick_down = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return
	if not KeybindManager.fresh_press(event):
		return
	var step := KeybindManager.page_step(event)
	if KeybindManager.panel_back(event):
		# Swapping interact with A, X or Y puts a field action on B.
		# The rider polls Input even when the viewport consumed the event.
		if event.is_action_pressed("jump") or event.is_action_pressed("attack") or event.is_action_pressed("skill"):
			get_viewport().set_input_as_handled()
			await get_tree().physics_frame
			close.call_deferred()
			return
		close()
	elif step:
		turn(step)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		turn(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		turn(1)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		turn(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event.is_action_pressed("interact"):
		close()
	elif event.is_action_pressed("ui_accept"):
		turn(1)
	else:
		return
	get_viewport().set_input_as_handled()
