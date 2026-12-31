extends RefCounted

# Each parcel and its service can be completed in either order. These two
# existing records are the receipt, even for a journey from before the gifts.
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
	"home":"拨云西翼", "parcel_job":"放纸鸢", "local_job":"拨帆", "name":"牵风", "move":"下落时按住刹车缓降",
}
const WHEEL := {
	"slot":Slot.HELMET, "part":"sled_gear", "service":"weight_in",
	"home":"旧磅道", "parcel_job":"送铜轮", "local_job":"矿车过磅", "name":"接势", "move":"迎面撞上巡兵前刹车蓄势",
}
const FLAG := {
	"slot":Slot.SWORD, "part":"sled_flag", "service":"cross_slope",
	"home":"折返火线", "parcel_job":"寄小旗", "local_job":"穿过三面旗", "name":"踏锋", "move":"空中斩中后可再跳一次",
}
const BY_SLOT := {
	Slot.GOGGLES:LAMP, Slot.SUIT:FLOAT_RING, Slot.SNOWBOARD:KITE, Slot.HELMET:WHEEL, Slot.SWORD:FLAG,
}


static func earned(gift: Dictionary) -> bool:
	return GameManager.has_story_flag(gift.part) and GameManager.has_story_flag(gift.service)


static func active(gift: Dictionary) -> bool:
	# Even the first pair of skis can carry the kite. The blade is never lost.
	return earned(gift) and (gift.slot == Slot.SWORD or EquipmentManager.refit_equipped(gift.slot))


static func hint(gift: Dictionary) -> String:
	if active(gift):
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
		return "学会" + gift.name + "　需装备" + kit
	return kit + " · " + gift.name + "　" + gift.move
