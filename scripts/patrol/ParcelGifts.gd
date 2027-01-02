extends RefCounted

# Each parcel and its service can be completed in either order. These two
# existing records are the receipt, even for a journey from before the gifts.
const Press := preload("res://scripts/patrol/ResinRun.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot
const LAMP := {
	"slot":Slot.GOGGLES, "part":"sled_lantern", "service":"lamp_fed",
	"home":"灯油坡", "parcel_job":"寄灯", "local_job":"添灯油", "name":"照铃", "move":"刹停时照亮下一口钟",
}
const FLOAT_RING := {
	"slot":Slot.SUIT, "part":"sled_float", "service":"coals_glow",
	"home":"烟柱坡", "parcel_job":"系浮圈", "local_job":"拨亮炭火", "name":"踏水", "move":"滑过融水时起跳借力",
}
const KITE := {
	"slot":Slot.SNOWBOARD, "part":"sled_kite", "service":"west_wheel",
	"home":"拨云西翼", "parcel_job":"放纸鸢", "local_job":"拨帆", "name":"牵风", "move":"下落时按刹车缓降，松开方向减速",
}
const WHEEL := {
	"slot":Slot.HELMET, "part":"sled_gear", "service":"weight_in",
	"home":"旧磅道", "parcel_job":"送铜轮", "local_job":"矿车过磅", "name":"接势", "move":"迎面撞上巡兵前刹车蓄势",
}
const FLAG := {
	"slot":Slot.SWORD, "part":"sled_flag", "service":"cross_slope",
	"home":"折返火线", "parcel_job":"寄小旗", "local_job":"穿过三面旗", "name":"踏锋", "move":"空中斩中后可再跳一次",
}
# Keep equipment captions and the work on the hill on the same records.
const HARE_FOUND := "bell_hare_found"
const HARE_HOME := "bell_hare_home"
const INLET := "narrows_ice_latch"
const OUTLET := "high_tide_sluice"
const WEST := "clock_west_water"
const EAST := "clock_east_water"
const WARP := "strung_warp"
const BY_SLOT := {
	Slot.GOGGLES:LAMP, Slot.SUIT:FLOAT_RING, Slot.SNOWBOARD:KITE, Slot.HELMET:WHEEL, Slot.SWORD:FLAG,
}


static func earned(gift: Dictionary) -> bool:
	return GameManager.has_story_flag(gift.part) and GameManager.has_story_flag(gift.service)


static func active(gift: Dictionary) -> bool:
	# Even the first pair of skis can carry the kite. The blade is never lost.
	return earned(gift) and (gift.slot == Slot.SWORD or EquipmentManager.refit_equipped(gift.slot))


static func can_tack() -> bool:
	return GameManager.has_story_flag(WARP) and EquipmentManager.has_equipment(Slot.SUIT) and active(KITE)


static func tack_hint() -> String:
	if not earned(KITE):
		return "在拨云西翼学会牵风，就能用新帆折返。"
	if not EquipmentManager.has_equipment(Slot.SUIT):
		return "穿上雪服，纸鸢就能带你折返。"
	return "纸鸢展开后，松开方向减速，反向可折返一次。"


# A long room can include a bridge, a camp and a row of lanterns
# several valleys apart. The nearby prop owns the temporary kit hint.
static func _nearby(room: String, prop: String) -> String:
	var world := GameManager.get_tree().current_scene
	if not world or room.is_empty():
		return ""
	var fixture = world.get_node_or_null(NodePath(room + "/" + prop))
	return fixture.kit_hint() if fixture else ""


static func hint(gift: Dictionary) -> String:
	# Keep one caption. A job already under way takes precedence over a
	# later invitation. Never hide a missing piece of the parcel itself.
	var room := GameManager.current_room_id
	var unopened := not GameManager.has_story_flag(gift.part) and not GameManager.has_story_flag(gift.service)
	if unopened and gift == KITE and Press.PRESSES.has(room):
		return Press.lesson(room)
	if unopened and gift == WHEEL:
		if GameManager.has_story_flag(INLET) and not GameManager.has_story_flag(OUTLET):
			return "满潮口　乘浮冰上升，向左跳去开闸"
		if room in ["narrows", "high_tide"] and not GameManager.has_story_flag(INLET):
			return "冻浦码头　登上双旗上方的冰坡，冲开冰闩"
	if gift == FLOAT_RING and earned(gift) and GameManager.has_story_flag(WEST) != GameManager.has_story_flag(EAST):
		return "踏水　从偏心桥东侧的融水起跳" if GameManager.has_story_flag(WEST) else "踏水　从偏心桥西侧的融水起跳"
	if active(gift):
		if room == "flag_fall" and gift == FLAG:
			return "踏锋　跃起斩旗，也能把灯送回家"
		if room == "flag_fall" and gift == LAMP:
			return "照铃　靠近高灯时刹车，灯会落到手里"
		if gift == FLOAT_RING and room in ["lens_cell", "mercury_bowl"]:
			return "踏水　镜前起跳，踏浪再跳能上高台"
		if gift == FLOAT_RING and room == "melt_nave" and GameManager.has_story_flag("bronze_eclipse"):
			return "踏水　在火轮下的融水起跳，追金燕越过铜镜"
		if gift == FLOAT_RING and room in ["hollow_aqueduct", "pendulum", "rescue_sails_vale", "melt_nave"]:
			return "踏水　在铜轮旁按住跳跃，随金鳟逆流而上"
		if gift == FLOAT_RING:
			var pool := _nearby(room, "CharRun")
			if not pool.is_empty():
				return pool
			if room in ["boot_point", "loop_pool"]:
				return "踏水　跟着金鳟起跳，顺水滑过断冰"
		if gift == WHEEL and room == "ore_petal":
			return "接势　落在蓝叶上，铜莲就会开"
		if gift == WHEEL and room in ["upstroke", "drawbar", "stop_box", "bent_pipe", "spare_axle", "bone_scale", "flame_basin"]:
			return "接势　迎着摆锤，在近身时刹车"
		if gift == KITE and room in ["nunatak", "lee_quarry", "spun_walk", "kite_yard", "white_bow"]:
			return "牵风　抓环后按住跳跃，刹车收线穿金环"
		if gift == KITE and room == "singing_roof":
			var roof := _nearby(room, "RoofDuet")
			if not roof.is_empty(): return roof
		if gift == KITE and room in ["weather_tower", "canvas_gully", "singing_roof", "wake_arch"]:
			return "牵风　提前跳起接帆，到风车旁反向跳回来"
		if gift == KITE and room == "rescue_sails_vale":
			return "牵风　滑过红帆起跳，就能直上栈桥"
		if gift == KITE and can_tack():
			return "牵风　下落按刹车，松开方向减速，反向折返"
		if gift == LAMP and not GameManager.has_story_flag(HARE_HOME):
			if GameManager.has_story_flag(HARE_FOUND):
				return "照铃　到望月湖肩，刹停照亮桥上的足迹"
			if room == "night_green":
				return "照铃　在高桥旁刹停，照亮雪中足迹"
		if gift == LAMP:
			var row := _nearby(room, "PaperLights")
			if not row.is_empty():
				return row
		if gift == LAMP and room in ["nunatak", "fray_cliff", "dyer_hall", "wind_mill", "storm_walk"]:
			return "照铃　在绸面下刹住起跳，直上高架"
		return gift.name + "　" + gift.move
	if earned(gift):
		return receipt(gift)
	var jobs: Array[String] = []
	if not GameManager.has_story_flag(gift.part):
		jobs.append(gift.parcel_job)
	if not GameManager.has_story_flag(gift.service):
		jobs.append(gift.local_job)
	return gift.home + "　" + "、".join(jobs) + "可学" + gift.name


static func receipt(gift: Dictionary) -> String:
	var kit: String = EquipmentManager.SLOT_NAMES[gift.slot]
	if not active(gift):
		if gift == FLOAT_RING:
			return "踏水　浮圈旁起跳，穿雪服后各处融水都能借力"
		return "学会" + gift.name + "　需装备" + kit
	return kit + " · " + gift.name + "　" + gift.move
