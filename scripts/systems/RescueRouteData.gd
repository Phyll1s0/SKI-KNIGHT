extends RefCounted

# Mouths sit over the original ski routes. Heights are surveyed against the nearest
# existing snow surface; the inside profile is authored west-to-east in equal spans.
const ROUTES := {
	"TestMap": {
		"id":"mail", "hall":"挂袋分拣道", "loft":"末班投递窗", "plate":"depot",
		"sign":"分拣道", "entrance":"沿木槽上到投递窗，找一张旧回执。出门时从里面抬闩。",
		"rear":"这里从里面开。入口在左边营火旁，找挂邮袋的木屋。",
		"west":Vector2(6010,750), "east":Vector2(7670,720), "rooms":["post_cutting","east_post"],
		"width":2140, "floor":[608,610,675,704,686,618,596], "access":"ramp", "upper":400,
		"landmark":"红布邮袋、木槽和二楼投递窗", "title":"没有姓名的收件人",
		"letter":"末班投递回执　冬字第十七号\n袋口封线：红，双结。签收人：　　　　\n纸张沿折痕缺右半。左下角有绿印一枚，宽不过两指。沾水易掉色。",
		"object":"麻布投递袋", "mark":"红绳分拣口"},
	"GlacierMaze": {
		"id":"thaw", "hall":"解冻渠", "loft":"铜炉样本库", "plate":"ice",
		"sign":"解冻渠", "entrance":"搭升斗去铜炉边找样本签。右边的门从里面开，通往旧巡山廊。",
		"rear":"门闩在里面。往左回营地，找商人身边的小冰门。",
		"west":Vector2(680,860), "east":Vector2(1404,270), "rooms":["melt_camp","nightwatch_gallery"],
		"width":2480, "floor":[555,597,706,768,727,612,587], "access":"lift", "upper":410,
		"landmark":"退冰水线与运送样本的升斗", "title":"一截不再结冰的管子",
		"letter":"退冰样签　冬字第十七号，右联\n取自三号立管背面，连红绒一缕。左缘有撕口，缺两角。\n背面透出一行秤码。末位受潮，请与秤房存根核对。",
		"object":"铜管样本签", "mark":"炉后铜铃"},
	"BlizzardHighlands": {
		"id":"sail", "hall":"旧风帆绳场", "loft":"缝帆夹楼", "plate":"depot",
		"sign":"绳场", "entrance":"到右边顺木板往左折，上夹楼找借针条。右边的门能回湖岸。",
		"rear":"门闩在里面。入口往左过营地，找红帆布棚。",
		"west":Vector2(4720,857), "east":Vector2(6490,940), "rooms":["lake_inlet","gauge_basin"],
		"interior_x":4100, "width":2680, "floor":[610,545,572,699,748,627,589], "access":"return_ramp", "upper":400,
		"landmark":"有缺口的风帆架、向西折回的搭板", "title":"借针条",
		"letter":"西窗值夜用物　子夜支，天亮还。\n借骨针一根，红线三尺。另领旧帆布一方。\n归还时针眼里有白绒。帆布去向一栏，墨迹印在了纸背。",
		"object":"风帆裁片", "mark":"湖堤风铃"},
	"IceCave": {
		"id":"echo", "hall":"回声排水廊", "loft":"听铃暗室", "plate":"ice",
		"sign":"排水廊", "entrance":"乘吊篮到听铃暗室，找试铃簿。右边的门能回断桥井。",
		"rear":"门闩在里面。沿左边的雪坡回去，过井口，找另一处木架洞口。",
		"west":Vector2(2745,650), "east":Vector2(3265,670), "rooms":["broken_bridge_well","broken_bridge_well"],
		"width":2820, "floor":[582,638,741,717,663,711,595,571], "access":"lift", "upper":378,
		"landmark":"青冰拱顶、试铃井与双股吊索", "title":"试铃簿上的小圆点",
		"letter":"试铃簿　下井第九夜\n头遍　圆点两枚，中间空半格。\n次遍　前一点偏左。后一点亦偏左。\n钟架未移。井壁滴水，间隔如昨。",
		"object":"试铃簿", "mark":"井下听铃口"},
	"SnowyPeak": {
		"id":"crown", "hall":"避雪巡更线", "loft":"末席瞭望台", "plate":"summit",
		"sign":"巡更线", "entrance":"从右边折上瞭望台，找巡更册。右边的门从里面开。",
		"rear":"门闩在里面。沿左边的雪坡滑下去，找药箱旁的小门。",
		"west":Vector2(1370,790), "east":Vector2(2330,550.5), "rooms":["crown_steps","crown_steps"],
		"width":2360, "floor":[682,701,642,558,514,569,609], "access":"return_ramp", "upper":320,
		"landmark":"朝村庄而非王座开着的瞭望窗", "title":"换班的空格",
		"letter":"巡更册　大雪夜，末班\n交班一栏糊了。接班一栏，纸面磨薄，透光可见背页。\n页脚补贴一溜窄纸，格线没描完。线头还别在书脊里。",
		"object":"两人值班簿", "mark":"避雪墙小门"},
}
