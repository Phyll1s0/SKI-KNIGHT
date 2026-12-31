extends Node

signal unlocked(id: String)

const Survey := preload("res://scripts/systems/AchievementSurvey.gd")
const Impact := preload("res://scripts/systems/BladeImpact.gd")
const ARCHIVE := "user://summit_medals.json"

# The artwork follows these rows. Stable IDs, never atlas indices, go to disk.
const ROWS := ["守锁与归途", "山中藏品", "技艺与远行", "隐秘回响"]
const MEDALS := [
	["boss1_defeated", "雪落无声", "越过第一道锁，让冰窟重归无声。"],
	["boss2_defeated", "风眼之中", "穿过第二道风门，在风眼里站稳脚跟。"],
	["boss3_defeated", "最后一炉", "解开第三道重锁，听见炉心停锤。"],
	["final_boss_defeated", "无人加冕", "推开山顶最后一扇门，看霜冠落雪。"],
	["home", "两碗热汤", "四道锁尽开，平安回村。"],
	["pages", "一页不少", "把六卷手记的每一页都装订好。"],
	["oaths", "雪誓成环", "集齐山中全部雪誓徽记。"],
	["refits", "匠人之手", "将四件雪具改良至满阶。"],
	["rooms", "不留白处", "踏遍雪山与两道鞍口。"],
	["summit", "整座雪山", "同一存档通关并收集 100%。"],
	["answer", "见招还招", "守锁者收招时近身还击。"],
	["edge", "借坡回锋", "高速刹车后，趁雪势未散出剑命中。"],
	["break", "断势", "用剑截断蓄招，或用破霜钉打破架势。"],
	["compasses", "两面风旗", "拿到领滑员与归途的两枚罗盘。"],
	["excursions", "远路有信", "走完五幕中的十五段远行。"],
	["return_ice", "原路奉还", "挥剑弹回冰球，并让它击中敌人。"],
	["double_cut", "一笔两划", "一剑同时命中两名敌人。"],
	["armored_bear_hidden_challenge_complete", "寸步不让", "以二档雪势迎击冲锋的铠甲冰熊。"],
	["bells", "隔山应答", "敲响两道鞍口的铃，在村里听见回应。"],
	["moon_song_returned", "月光有谱", "让村口的铃唱出你落在月脊上的节拍。"],
	["ending_lamps", "灯火连山", "五卷合订，五站通明，双钟应答，接过山路的下一班。"],
	["white_night_echo", "白夜尽头", "踏入裂口深处，斩散学着骑士剑步的白夜回响。"],
	["ending_aurora", "第六张底片", "极光落窗，在炉火边按下属于自己的快门。"],
]
const SECRETS := ["return_ice", "double_cut", "armored_bear_hidden_challenge_complete", "bells", "moon_song_returned",
	"ending_lamps", "white_night_echo", "ending_aurora"]

var survey: Survey:
	get:
		if survey == null:
			survey = Survey.new()
		return survey
var earned := {}
var _queued := false
var _dirty := false


func _ready() -> void:
	_load_archive()
	_backfill()
	var notice := preload("res://scripts/ui/AchievementToast.gd").new()
	notice.name = "Notice"
	add_child(notice)
	unlocked.connect(notice.push)
	GameManager.story_flag_changed.connect(_changed)
	GameManager.room_discovered.connect(_changed)
	StoryLogManager.entry_read.connect(_changed)
	SnowOathManager.oath_unlocked.connect(_changed)
	EquipmentManager.equipment_changed.connect(_changed)
	SkillManager.skill_unlocked.connect(_changed)


func _backfill() -> void:
	for slot in range(1, SaveSystem.SLOT_COUNT + 1):
		var data := SaveSystem.read_slot(slot)
		if not data.is_empty():
			_credit(survey.measure(data), slot, false)
	_flush()


func _load_archive() -> void:
	if not FileAccess.file_exists(ARCHIVE):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE))
	if not saved is Dictionary:
		return
	for medal in MEDALS:
		var id: String = medal[0]
		var slot: Variant = saved.get(id)
		if typeof(slot) in [TYPE_INT, TYPE_FLOAT] and slot >= 1 and slot <= SaveSystem.SLOT_COUNT \
				and slot == int(slot):
			earned[id] = int(slot)


func _flush() -> void:
	if not _dirty or GameManager.developer_mode_enabled:
		return
	var result := SaveSystem.replace_file(ARCHIVE, JSON.stringify(earned).to_utf8_buffer())
	if result == OK:
		_dirty = false
	else:
		push_warning("Could not record achievements: " + error_string(result))


func _award(id: String, slot: int, announce := true) -> void:
	if earned.has(id) or GameManager.developer_mode_enabled:
		return
	earned[id] = slot
	_dirty = true
	if announce:
		unlocked.emit(id)


func _credit(progress: Dictionary, slot: int, announce: bool) -> void:
	for id in progress:
		var tally: Vector2i = progress[id]
		if tally.y > 0 and tally.x == tally.y and index_of(id) >= 0:
			_award(id, slot, announce)


func _changed(_key: Variant, _value: Variant = null) -> void:
	if GameManager.developer_mode_enabled or _queued:
		return
	_queued = true
	_review.call_deferred(SaveSystem.active_slot)


func _review(slot: int) -> void:
	_queued = false
	if GameManager.developer_mode_enabled or slot != SaveSystem.active_slot:
		return
	_credit(survey.current(), SaveSystem.active_slot, true)
	_flush()


func on_cut(hit: Impact, stored_edge: bool, targets: int) -> void:
	if GameManager.developer_mode_enabled or hit.damage <= 0:
		return
	if hit.counter:
		_award("answer", SaveSystem.active_slot)
	if hit.kind == Impact.Kind.BREAK:
		_award("break", SaveSystem.active_slot)
	if stored_edge:
		_award("edge", SaveSystem.active_slot)
	if targets >= 2:
		_award("double_cut", SaveSystem.active_slot)
	_flush()


func on_return_hit() -> void:
	_award("return_ice", SaveSystem.active_slot)
	_flush()


func index_of(id: String) -> int:
	for i in MEDALS.size():
		if MEDALS[i][0] == id:
			return i
	return -1


func concealed(id: String) -> bool:
	return id in SECRETS and not earned.has(id)


func progress(in_game: bool) -> Dictionary:
	if in_game and not GameManager.developer_mode_enabled:
		return survey.current()
	return survey.measure(SaveSystem.read_slot(SaveSystem.active_slot))
