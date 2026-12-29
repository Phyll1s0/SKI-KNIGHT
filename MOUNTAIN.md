# The mountain

[SKI KNIGHT](README.md) · [Controls](CONTROLS.md) · [Soundtrack](SOUNDTRACK.md) · [Development](DEVELOPMENT.md)

<a id="maps"></a>
## Reading the two maps

The early trail gives you a bearing between the village arch and the first camp. Your own tracks fill in the terrain as you ski. On a switchback, follow the gold line for the current level and look for the other visited levels in blue.

Each save records explored snow in `96×72` world cells. Reuniting the early sled letters widens your charting brush while wearing goggles. **Visited-only sketching (`ChartPlaces`)** stamps camps, sheds, cave mouths, and chambers only after you reach them—keeping the chart free of enemy radar or item checklists.

- **Hold-to-Peek Pocket Map (`Hold Tab` / `Hold R3`).** Unfolds a dark topographic survey sheet in the upper right without pausing, showing inked snowlines, your rider marker, a fading ski trail, and visited marks. Release to clear.
- **Side-Elevation Mountain Atlas (`M` / `Back`).** Switch between the silver-ink regional overview (`全山`) and zoomed terrain snowlines (`雪道`), cycle filters (`Enter` / `A`), and **click any paired cave mouth** to inspect a live inset of its destination snowline before crossing. The **Pathfinding Bell** (`寻路铃`) sketches one room ahead without naming it or spoiling its contents.

If you’re carrying a part, a mark can point you back to a handoff point you’ve already seen. The mark disappears when the part is fitted. See [map controls](CONTROLS.md#reading-the-mountain) for panning, zoom and cave inspection.

![Starfrost Glacier side-elevation mountain chart drawn in silver ink over nocturnal peaks](docs/blog/images/region-map.webp)

<sub>In-engine Starfrost Glacier chart (expanded for demonstration) connecting Melt Camp, Weighbridge, East Cirque, Survey Balloon station, and Starfrost Vault.</sub>

<a id="the-mountain"></a>
## From the cabin to the summit

Across **371 rooms**, the mountain spans **19 map scenes**. Fourteen are independent routes and hubs. Five are built into the slopes around them: the Weighhouse and East Cirque, Survey Lake, the Under-Ice Works, and the Chain Foundry.

| Act & Region | Landmarks & Route Structure | Lockkeeper |
| --- | --- | --- |
| **Prologue · Dawn Cabin & Village** | Leave the warm hearth (`IntroCabin`), step through the two-way home door onto the village street and smith's yard, and pass under the timber arch onto the first slope. | — |
| **Act I · Northridge Pass** (`北岭山口`) | Old test slope, wind pennants, bell and **Snow Shed** roof jump, cedar valley, wind-bell shelter (`风铃雪棚`), lift gorge, mentor observatory, masonry **Mail Viaduct**, and the eight-room **Lost Post Road** (`LastPost`). | — |
| **Act II · Starfrost Glacier** (`星霜冰川`) | Melt camp, **Pack-Sled Merchant** (`驮橇行商`), **Wind-Snow Shed** (`风雪工棚`, with artisan bench), three low-friction ice tongues, lowerable **Glacier Weighbridge**, frosted first-lock porch, two-level **East Cirque** border pass with patrol-clasp chest, and the **Survey Balloon** ascending to the cloud station and **Haul Gallery**. | **Lan Zhao** *(`星霜冰窟` · First Lock)* |
| **Act III · Windbreak Ridge** (`折风高脊`) | Cycling crosswinds, calibrated wind vane, **Leeward Artisan Shed** (`避风匠棚`), updraft rifts, frozen **Survey Lake** loop, **Spillway Sails**, and the **Wind-Return Flag Run** (`回风旗谷`) guarding the chapel approach. | **Herzen** *(`风眼礼堂` · Wind Sorcerer)* |
| **Act IV · Deepwell Ice Cave** (`深井冰窟`) | Darkness veil widened by braking or Nightglow Goggles, blue entrance lantern, buried river, lit hoist in the **Under-Ice Works**, **Chain Foundry** freight bucket, and the **Bronze Choir** (`CastingCanal` → `Counterpoise` → `BellCourt`, home of the optional **Bronze Cantor**). | **Orma** *(`铸锁炉心` · Third Lock)* |
| **Act V · Crown Summit** (`雪冠绝顶`) | Alpenglow ridge, jetstream gusts, **Star-Hung Flag Ridge** (`悬星旗脊`), **Crownless Sanctum** (with broken-crown rematches and the hidden **White Night** rift), and the post-boss **Homeward New Snow Run** (`归程新雪道`) with updraft ribbons and high flag-walk back toward the valley. | **Snow King** *(`无冠圣堂` · The Last Gate)* |
| **Epilogue · Foothill Village** (`山脚村庄`) | Signal wire holding five station return lamps, collection memorials, responsive villagers, warm supper inside the cabin, and the road back up to Northridge Pass. Unlock the deepest ending to awaken the **aurora** over the village and cabin windows and take the sixth glass photograph. | — |

<a id="five-act-switchbacks"></a>
## Switchbacks and the Village Album

Send a parcel down from each circuit to help a child build a sled. Five hidden rooms also have switchbacks that lead to a tool and a keepsake. You can use the tool or pick up the keepsake first. Pair each keepsake with a photograph at the village drying rack to uncover a memory.

Look for a short cord beside the ski tracks at a turn. A raised end points to a jump. A hanging end marks a drop you can ski off. On the map, the ledge under your skis glows gold. Select a photograph in the Bell Chronicle and press the brake button to see what you left behind.

<details>
<summary><strong>五幕山路更新 · 展开查看走法与物件对照（含探索提示）</strong></summary>

**沿路寄件。** 每一幕都有一件东西可以寄回村。先拿物件或先办当地的事都行。比如在旧磅道，松闸只能放下铜轮，还得让矿车过磅。回村按 **F** 看小橇上的纸条，五件齐了就能试橇。

**循着底片找旧物。** 五间隐藏房共添了 19 段可滑雪面。站稳后按 **F**，装置和旧物各记一步。先拿到回邮戳也没关系，沿右侧滑下两层，就能在长木台上找到印泥。

**认折返点。** 绳头扬起来就顺着它跳，垂在雪沿外就滑下去。在封炉配重窖，第一处从右沿滑出，落稳后换向，从左沿滑下第二层。做完一边的事，另一边的绳结会亮起暖光。

**看脚下的高度。** 按住 **Tab** 看随身图，或按 **M** 打开区域图的雪道视图。金线是脚下这一层，青线是已探过的其他折返段。沿路走近装置或旧物后，图上才会留下对应标记。

![从左到右依次是回邮戳、红绳结、小风带、杯底拓片和背带扣](game/assets/sprites/afterlight_details.svg)

| 幕 | 隐藏房与走法 | 装置 | 旧物 | 底片拍摄地 |
| --- | --- | --- | --- | --- |
| 一 | 暖灰暗仓 · 踏上旧桥，沿横梁折回信架 | 调印泥 | 回邮戳 | 朝日投递台 |
| 二 | 灯芯井 · 沿冰岸折返，跳过水口 | 收吊绳 | 红绳结 | 绞盘暗室 |
| 三 | 叠帆间 · 顺着弯梁上攀，在高处转向 | 转风轮 | 小风带 | 回风轮室 |
| 四 | 封炉配重窖 · 从右沿滑下，再掉头滑下左沿 | 落铜模 | 杯底拓片 | 炉心厅 |
| 五 | 失焦镜室 · 先回到中层，再从右边的尖脊折上顶台 | 转镜架 | 背带扣 | 失焦镜室 |

**看回访夹签。** 按 **N** 打开回铃手记，选中已经拍到的底片，按 **S** 或点「回访夹签」。比如已找到红绳结，夹签会提醒你回灯芯井转绳盘。改过键的话，以夹签上的提示为准。

**回村翻相纸。** 拿到一张底片，或完成一件旧物的两步互动后，就能在村口找到晒片架。按 **F** 打开，用左右键翻页。只拿到其中一样时，另一边会留下线索。两样都找到后，再回来读这段往事。相册沿用原有的五张底片，手记仍为 72 页。听完第一次回村的欢迎，再带着旧物回来，村民还会聊起你走过的地方。结局专属场景保留原来的对白。

</details>

## Connected circuits and hidden layers

- **Two lines down the same slope.** Across the five circuits, 59 rooms follow the main ridge and 159 branch off it. Many have an upper crossing and a lower run. Take the high bridge over fractured ice, catch the wind in an abbey sail, or cut a crystal to light the way beneath the foundry hammers. Miss a jump and you can keep skiing below.
- **Five Outlying Circuits (`ForestPost`, `RimeWorks`, `WindAbbey`, `ChimeFault`, `MoonTraverse`).** Each act loops into a full mountain circuit—the Cedar Post Road (with timber runout buffers, uphill climb-carry bells, and optional `MailRelay` pouches), Glacier Aqueduct (with glass gauge columns and sluice valves), Windwheel Abbey (with paired landmarks and spindle vane recovery), Under-Shaft Chime Fault, and Crescent Moon Traverse—with its own architecture, regional patrols, 15 excursion trials, and photographic glass plates.
- **Behind the Trail (`RescuePassage` & `BackMountain`).** Beside each act's rescue bell sits a recessed mountain arch (`F` on the ground) hiding an interior mechanism (sorting racks, thawing pipes, storm sails, acoustic shaft, watchtower telescope), a one-way shortcut latch, a witness letter, and a back-mountain keepsake.
- **Mountain Wells & Summit Workshops (`MountainWell` & `SummitWorkshop`).** Ride an updraft through windmill beams, a hoist behind frozen falls, or a moonlit arcade to reach three elite-guarded workshops awarding refit materials and permanent fittings.
- **Late Compass Flag Runs (`FlagRun`).** Two aerial pennant courses (`回风旗谷`, `悬星旗脊`) guard the late chambers. Missing a gap resets cleanly to the last blue flag without losing health; clearing each run earns a permanent compass (`领滑罗盘` / `归途罗盘`) and unlocks a surface return bypass (catching overshoots cleanly at earned bells).
- **Cross-Divide Corridors (`PackTraverse` & `NorthTraverse`).** Link all five acts through home-opened saddle stations, uniting the high roads directly once the sun and moon survey plates are returned.

![The red-and-cream Survey Balloon waiting on the glacier cliff edge above the mist](docs/blog/images/glacier-balloon.webp)

<sub>The <strong>Survey Balloon</strong> at <code>探空台</code> lifts the knight into the cloud weather station above Starfrost Glacier, opening the aerial Haul Gallery and one of the mountain's five glass plates.</sub>

| Act I · Mail Viaduct | Act II · Glacier Weighbridge |
| :---: | :---: |
| ![The knight carving across the snow-covered posthouse roof beneath towering masonry viaduct arches and sunrise peaks](docs/blog/images/mail-viaduct.webp) | ![The knight carving down a glacier ramp beneath translucent cyan ice and a giant brass weighbridge dial](docs/blog/images/glacier-ice.webp) |
| Stone viaduct arches and pine-lined roofs overlooking the sunrise valley. | Translucent blue glacier overhangs, weighbridge mechanics, and low-friction ice slopes. |

| Act III · Frozen Survey Lake | Act V · Alpenglow Summit Descent |
| :---: | :---: |
| ![The knight skiing across cracked turquoise highland lake ice past a timber windmill wheelhouse and trestle piers](docs/blog/images/survey-lake.webp) | ![The knight carving beneath a timber bridge and natural stone arch under green auroras and alpenglow peaks](docs/blog/images/summit-descent.webp) |
| Cracked highland lake ice, timber wheelhouses, and storm-swept mountain ridges. | Soaring snowbridges, timber decks, and aurora-lit peaks along the summit descent. |
