extends "res://scripts/ui/SlopeLesson.gd"

# The camp, its moraine and the lip over the camp overlap horizontally.
# Classify boots against the actual profiles, even if the room box still
# belongs to the adjacent ice bank during a jump.
enum { LOW, MIDDLE, RIDGE }
const Guide := preload("res://scripts/systems/AscentGuide.gd")
const GEAR := "haul_brake_released"
const FIRE := "cirque_burner_lit"
const PIN := "cirque_haul_pin"
const BOX := "cirque_matches"
const WON := "boss1_defeated"
var _ice: Node2D
var _hall: Node2D


static func level(ice: Node2D, foot: Vector2) -> int:
	var x := foot.x
	if x < ice.RIDGE_W[0].x:
		return RIDGE if x >= 1100 and foot.y < 435 else LOW
	if x > ice.RIDGE_E[-1].x + 12:
		return LOW
	if x >= ice.BENCH[0].x - 15 and x <= ice.BENCH[-1].x + 13:
		var height: float = ice._height(ice.BENCH, x)
		if absf(foot.y - height) < 38:
			return MIDDLE
		if foot.y > height:
			return LOW
	return RIDGE if foot.y < 590 else LOW


static func _above_well(ice: Node2D, x: float) -> bool:
	return x > ice.RIDGE_M[2].x + 150.0 and x < ice.RIDGE_E[2].x - 40.0


static func moraine(world: Node2D, boot: Vector2, step: Dictionary) -> void:
	var scales: Node2D = world.get_node("Weighhouse")
	if scales.on_pan(boot):
		if GameManager.has_story_flag(scales.FLAG):
			step.tip = "向右跳上送橇道，沿冰槽滑下去找红帐篷。"
			step.action = "jump"
		else:
			step.tip = "到秤盘中间拉手闸，向右跳上雪槽。也能从右边滑回谷底。"
	elif boot.y > 762 and boot.x < 2160:
		if not GameManager.has_story_flag("glacier_melt_beacon_lit"):
			if boot.x < 945:
				step.tip = "沿谷底向右找红帐篷。点燃坡顶的烽火能融掉冰刺。"
			else:
				step.tip = "向右跳过冰刺，去红帐篷开箱。也可以回营地点火融冰。"
				step.action = "jump"
		elif world.get_node("CampShoal").at_spring(boot):
			step.tip = "跟金鳟向右跳上秤盘，避开冰猫。沿谷底也能到红帐篷。"
			step.action = "jump"
	elif boot.y < 625 and boot.x > 1450 and boot.x < 2870:
		step.tip = "向右滑过送橇道，顺坡回到谷底找红帐篷。"
		step.action = "move_right"


static func tent(ice: Node2D, foot: Vector2) -> Dictionary:
	var tier := level(ice, foot)
	if tier == MIDDLE:
		var lip: Vector2 = ice.BENCH[-1]
		return Guide.point(ice.to_global(lip), "冰台尽头", "沿冰台向右，到头滑下。落地后向左折回红帐篷。", "turn")
	if tier == RIDGE:
		if _above_well(ice, foot.x):
			var mouth: Vector2 = ice.RIDGE_M[-1].lerp(ice.RIDGE_E[0], 0.5)
			var drop := Guide.point(ice.to_global(mouth), "鸣风井口", "滑出井沿，离地时按住刹车。落到谷底再向左找红帐篷。", "wind")
			drop.action = "brake"
			var x: float = ice.get_node("Chimney").position.x
			var tent_at: Vector2 = ice.get_node("PatrolChest").global_position
			drop.landing = ice.to_global(Vector2(x, ice._valley_y(x)))
			drop.beyond = Guide.point(tent_at, "红帐篷", "落到谷底，往左滑到帐篷前。按住打开铁箱，取出火柴。", "EastCirque/PatrolChest")
			return drop
		if foot.x < ice.RIDGE_M[-1].x:
			var rope := ice.get_node("TentRope")
			return Guide.point(rope.global_position, rope.LABEL, "两盏灯之间有个绳环。拉绳落到冰台，再往右滑下去。",
					"work", "EastCirque/TentRope")
		var edge: Vector2 = ice.RIDGE_E[-1]
		return Guide.point(ice.to_global(edge), "高台尽头", "沿高台滑过气球，落下后向左折回红帐篷。", "turn")
	return Guide.point(ice.get_node("PatrolChest").global_position, "红帐篷的火柴",
			"走谷底，到红帐篷边按住打开铁箱。", "work", "EastCirque/PatrolChest")


static func updraft(ice: Node2D, foot: Vector2) -> Dictionary:
	var x: float = ice.get_node("Chimney").position.x
	var spot: Vector2 = ice.to_global(Vector2(x, ice._valley_y(x)))
	var tip := "在风柱中央起跳，升到高处再向右滑。"
	if level(ice, foot) == MIDDLE:
		tip = "先从冰台右端滑下去。到风柱中央起跳，升高后再向右。"
	var rise := Guide.point(spot, "鸣风井", tip, "wind")
	var basket := ice.get_node("SoundingBalloon")
	rise.landing = ice.to_global(ice.RIDGE_E[0])
	rise.beyond = Guide.point(ice.to_global(basket.docks[0]), "测风气球", "落到右边的高台就能登篮。灯芯还没亮，先用火柴点火。", "balloon")
	return rise


static func winch(world, here: Vector2) -> Dictionary:
	var hall: Node2D = world.get_node("HaulGallery")
	var foot := hall.to_local(here) + Vector2.DOWN * 24
	if not GameManager.has_story_flag(GEAR):
		return Guide.point(world.get_node("LiftBrake").global_position, "绞盘", "沿井底到绞盘旁，松开升降台的刹车。", "work", "LiftBrake")
	var car := hall.get_node("DrumBasket")
	if foot.y > 698 or foot.x >= 3890:
		if foot.y < 685 and foot.x > 4040:
			return Guide.point(hall.to_global(Vector2(3850, 666)), "绞盘上层", "向左落到吊篮另一边的雪台，沿上层去找石门。", "turn")
		var below: Vector2 = car._start + Vector2.UP * 10
		var hint := "在绞盘右边停上升降台，等它到顶再往左。"
		if absf(foot.x - car.position.x) < 108 and absf(foot.y + 10 - car.position.y) < 19:
			below = car._end + Vector2.UP * 10
			hint = "等到顶再向左跳，沿上层找石门。"
		var stage := Guide.point(below, "升降台", hint, "lift")
		stage.action = "jump" if foot.y < 706 else "brake"
		return stage
	if foot.x > 2410:
		return Guide.point(hall.to_global(Vector2(2303, 567)), "第一处断口",
				"滑到红旗旁，向左跳到对面的雪台。掉下去就回右边搭升降台。", "flag")
	if foot.x > 1350:
		return Guide.point(hall.to_global(Vector2(1250, 433)), "第二处断口",
				"从左边的台沿向左跳，落到石门前的雪台。", "flag")
	return Guide.point(world.get_node("VaultMouth").global_position, "岚爪的石门",
			"从石门进去挑战岚爪。", "cave", "VaultMouth")


func _ready() -> void:
	super()
	_ice = get_parent().get_node("EastCirque")
	_hall = get_parent().get_node("HaulGallery")


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(rider) or not rider.can_take_trail_action(): return
	var foot := rider.global_position + Vector2.DOWN * 24
	var won := GameManager.has_story_flag(WON)
	if _hall.view.has_point(foot):
		_gallery(_hall.to_local(foot), won)
		return
	if foot.x < 3620:
		if rider.is_on_floor() and foot.y > 530:
			_moraine(foot)
		return
	if won or foot.y < -1390: return
	if foot.x >= 9550:
		if foot.y < -300 and rider.is_on_floor():
			_station(foot.x)
		return
	if foot.x > 8370 or GameManager.has_story_flag(PIN) or not get_parent().get_node("SledHatch").locked():
		return
	if not GameManager.has_story_flag(BOX) and not GameManager.has_story_flag(FIRE):
		if not rider.is_on_floor(): return
		match level(_ice, foot):
			RIDGE:
				if _above_well(_ice, foot.x):
					fork(_ice, "brake", "滑出井沿再按住刹车，下井找火柴")
				elif foot.x > 4190 and foot.x < 5630:
					fork(_ice, "interact", "两盏灯之间拉绳，去红帐篷")
			MIDDLE:
				if foot.x > 4390:
					fork(_ice, "move_right", "滑下右边冰台，回头找红帐篷")
			LOW:
				if foot.x > 5650 and foot.x < 6630:
					fork(_ice, "move_left", "红帐篷在左边，先去取火柴")
		return
	_draft(foot)


func _moraine(foot: Vector2) -> void:
	var works := get_parent().get_node("Weighhouse")
	if works.on_pan(foot):
		if GameManager.has_story_flag(works.FLAG):
			fork(works, "jump", "向右跳上送橇道")
		elif foot.x < 1390:
			fork(works, "move_right", "到右边的秤盘手闸旁")
		elif foot.x > 1550:
			fork(works, "move_left", "回头拉手闸，合上秤桥")
	elif foot.y < 600 and foot.x > 2260 and foot.x < 2575 and rider.velocity.x > 0:
		fork(works, "jump", "跳过送橇道上的冰刺")


func _station(x: float) -> void:
	var basket := _ice.get_node("SoundingBalloon")
	if not GameManager.has_story_flag(PIN):
		var pin := _ice.get_node("HaulPin")
		if x > pin.global_position.x + pin.interaction_radius:
			fork(pin, "move_left", "向左取红绳上的绞盘销")
		elif x < pin.global_position.x - pin.interaction_radius:
			fork(pin, "move_right", "向右取红绳上的绞盘销")
	elif x < basket.global_position.x:
		fork(basket, "move_right", "向右回到气球旁")
	else:
		fork(basket, "move_left", "向左搭气球回鞍口")


func _draft(foot: Vector2) -> void:
	var shaft: Node2D = _ice.get_node("Chimney")
	var gap := foot.x - shaft.global_position.x
	if absf(gap) > 679: return
	if not rider.is_on_floor():
		if absf(gap) < 215 and foot.y < 412 and foot.y > 112:
			fork(shaft, "move_right", "往右落到气球旁")
	elif foot.y > 645:
		if absf(gap) < 69:
			fork(shaft, "jump", "松开刹车起跳，升高再向右")
		else:
			fork(shaft, "move", "向右找竖起的风袋" if gap < 0 else "向左回到风袋下")
	elif gap < -86:
		fork(shaft, "jump", "从崖边向右跳，去气球旁")


func _gallery(foot: Vector2, won: bool) -> void:
	if not rider.is_on_floor(): return
	if won:
		if foot.y < 518 and foot.x < 963:
			fork(_hall, "move_left", "向左滑下台阶，回井底出口")
		return
	if not GameManager.has_story_flag(GEAR):
		if foot.x < 888: fork(_hall, "move_right", "沿井底往右找绞盘")
		elif foot.x >= 3190: fork(_hall, "interact", "先在升降台左边松闸")
		return
	if foot.x > 3815 and foot.x < 4112:
		if foot.y < 700:
			fork(_hall, "jump", "向左跳上雪台")
		elif foot.y < 1090:
			fork(_hall, "brake", "等升降台到顶，再向左跳")
		else:
			fork(_hall, "brake", "停在升降台上")
	elif foot.y <= 699 and (foot.x > 2520 and foot.x < 3090 or foot.x > 1450 and foot.x < 1976):
		fork(_hall, "jump", "到左边台沿起跳，跳过断口")
