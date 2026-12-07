extends RefCounted

# Mouths sit over the original ski routes. Heights are surveyed against the nearest
# existing snow surface; the inside profile is authored west-to-east in equal spans.
const ROUTES := {
	"TestMap": {
		"id":"mail", "hall":"挂袋分拣道", "loft":"末班投递窗", "plate":"depot",
		"west":Vector2(6010,750), "east":Vector2(7670,720), "rooms":["post_cutting","east_post"],
		"width":2140, "floor":[608,610,675,704,686,618,596], "access":"ramp", "upper":400,
		"landmark":"红布邮袋、木槽和二楼投递窗", "title":"没有姓名的收件人",
		"letter":"药橇的签收栏空着。翻过纸，背面全是小小的手印。最小的那枚沾了铜绿，掌心画着半颗星。\n纸角有一行小字：『另一半跟暖炉走了。』",
		"object":"麻布投递袋", "mark":"红绳分拣口"},
	"GlacierMaze": {
		"id":"thaw", "hall":"解冻渠", "loft":"铜炉样本库", "plate":"ice",
		"west":Vector2(680,860), "east":Vector2(2020,253), "rooms":["melt_camp","nightwatch_gallery"],
		"width":2480, "floor":[555,597,706,768,727,612,587], "access":"lift", "upper":410,
		"landmark":"退冰水线与运送样本的升斗", "title":"一截不再结冰的管子",
		"letter":"围巾裹着半张回执，铜绿的手印恰好拼成一颗星。\n『师父，药到了。岚爪还守着空橇，不肯走。』\n两张薄纸合在镜前，远处的雪纹也清楚了。",
		"object":"铜管样本签", "mark":"炉后铜铃"},
	"BlizzardHighlands": {
		"id":"sail", "hall":"旧风帆绳场", "loft":"缝帆夹楼", "plate":"depot",
		"west":Vector2(4380,808), "east":Vector2(6490,940), "rooms":["lake_inlet","gauge_basin"],
		"width":2680, "floor":[610,545,572,699,748,627,589], "access":"return_ramp", "upper":400,
		"landmark":"有缺口的风帆架、向西折回的搭板", "title":"反缝的一针",
		"letter":"守卫的手套缝反了。师父把自己的名字也反着绣在另一只上：下次风停，他们就知道该把这两只手套还给谁。",
		"object":"风帆裁片", "mark":"湖堤风铃"},
	"IceCave": {
		"id":"echo", "hall":"回声排水廊", "loft":"听铃暗室", "plate":"ice",
		"west":Vector2(2745,650), "east":Vector2(3265,670), "rooms":["broken_bridge_well","broken_bridge_well"],
		"width":2820, "floor":[582,638,741,717,663,711,595,571], "access":"lift", "upper":378,
		"landmark":"青冰拱顶、试铃井与双股吊索", "title":"第二声并不是回声",
		"letter":"墙上的试铃簿每一行都隔了半拍。原来巨人一直在另一端回铃。他举起的不是敲门的拳头，是替井下的人托住横梁的手。",
		"object":"试铃簿", "mark":"井下听铃口"},
	"SnowyPeak": {
		"id":"crown", "hall":"避雪巡更线", "loft":"末席瞭望台", "plate":"summit",
		"west":Vector2(1370,790), "east":Vector2(2330,550.5), "rooms":["crown_steps","crown_steps"],
		"width":2360, "floor":[682,701,642,558,514,569,609], "access":"return_ramp", "upper":320,
		"landmark":"朝村庄而非王座开着的瞭望窗", "title":"换班的空格",
		"letter":"前几页，每一班都是同一个名字。最后一页，王自己把格子画宽了。师父在旁边写：先留两个位置；总会有人来接。",
		"object":"两人值班簿", "mark":"避雪墙小门"},
}
