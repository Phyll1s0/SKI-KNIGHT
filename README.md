<div align="center">

# SKI KNIGHT

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/World-19%20Maps%20%C2%B7%20371%20Rooms-3A7CA5" alt="19 maps and 371 rooms across five acts, five circuits, and village">
  <img src="https://img.shields.io/badge/Chronicle-72%20Pages%20%C2%B7%2023%20Medals-8C6D46" alt="72 bound chronicle pages and 23 achievements across two pages">
  <a href="https://github.com/Phyll1s0/SKI-KNIGHT/actions/workflows/checks.yml"><img src="https://github.com/Phyll1s0/SKI-KNIGHT/actions/workflows/checks.yml/badge.svg?branch=main" alt="Repository checks on main"></a>
</p>

<p>
  <a href="#run">Play locally</a> &middot;
  <a href="#controls">Controls</a> &middot;
  <a href="#the-mountain">Mountain</a> &middot;
  <a href="#soundtrack">Soundtrack</a> &middot;
  <a href="#screenshots">Screenshots</a> &middot;
  <a href="#architecture">Development</a>
</p>

<img src="images/mountain-at-dawn.png" alt="SKI KNIGHT mountain environment artwork at dawn" width="100%">

<sub>Project environment artwork. In-engine screenshots below.</sub>

</div>

<a id="gameplay"></a>

The soup is still warm on the stove. Next to a brass bell, a note says your mentor’s medicine sled stopped short of the first lock. Lan Zhao has never left that bell ringing through the night.

In **SKI KNIGHT** (踏雪骑士), you can spend the speed from a downhill run on a sword strike or a jump to a higher ledge. Follow the sled tracks across **19 connected maps**, face four lockkeepers and piece together a story from letters and glass plates. Your route back to the village can change how the journey ends.

![The knight carving across the sunlit Northridge Pass ridge on twin skis with the brass-and-ink trail gauge](images/snow-entrance.webp)

<a id="run"></a>
## Play locally

Open [`project.godot`](project.godot) in **Godot 4.6.2** (standard edition). Let the first import finish and press **F5**. If `godot` is on your path, you can open the editor from a terminal.

```sh
git clone https://github.com/Phyll1s0/SKI-KNIGHT.git
cd SKI-KNIGHT
godot --editor --path .
```

After import, `godot --path .` launches the game directly. The interface is in Simplified Chinese. Choose **开始游戏** (Start) to open the journey book. Slots 01–03 are on the first page and 04–05 are on the second. The book opens at the last active slot. Choose an empty **新旅程** slot to start in the cabin or select a saved journey to resume at its checkpoint.

## Controls

Steer with `A` and `D`, brake with `S`, jump with `Space`, swing with `J` and interact with `F`. Rest at a camp to heal and save. To start over in an occupied slot, select **重新开始** under its preview. The confirmation defaults to **保留存档** (Keep).

<details>
<summary>Keyboard and controller bindings</summary>

### Skiing and combat

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Move | `A` / `D` *(or `←` / `→`)* | Left Stick / D-Pad |
| Jump / Double Jump | `Space` *(or `W` / `↑`)* | `A` |
| Brake / Carving Dash (hold direction) | `S` *(or `↓`)* | `RT` or `L3` |
| Edge Spring | Hold `S` to a stop at speed, then `A` or `D` + `Space` | Hold `RT` or `L3` to a stop, then direction + `A` |
| Melee Attack (ground or aerial) | `J` | `X` |
| Technique (`招式`, Ice Blade) | `K` | `Y` |
| Interact / Enter Arch / Board Balloon / Home Door | `F` | `B` |

### Reading the mountain

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Glance at Pocket Map | Hold `Tab` | Hold `R3` *(Right Stick Press)* |
| Regional Elevation Atlas | `M` | `Back` / `View` |
| Return to your skier on the regional map | Tap `Tab` or click the portrait | Tap `R3` |
| Pan a zoomed map | Drag or `Shift` + arrows | Right Stick |
| Inspect rooms / follow a paired cave | Arrows / `F` or click the entrance | D-Pad / `X` |
| Cycle Atlas Filters | `Enter` | `A` |
| Zoom Map | `=` / `-` *(or scroll)* | `LB` / `RB` |

Compare the elevation of your tracks with the landing above or below you. The [map guide](#maps) explains how to follow a cave.

### Journal and gear

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Bell Chronicle (`回铃手记`) / Turn Pages | `N`, then `←` / `→` or `PgUp` / `PgDn` | D-Pad Up, then Left / Right or `LB` / `RB` |
| Chronicle — read / pin / show origin / play chimes | `J` / `K` / `M` / `S` | `X` / `Y` / `Back` / `L3` or `RT` |
| Fold or unfold a return note on a photograph | `S` or click the note | `L3` or `RT` |
| Field Kit (`徽记 · 雪具 · 招式`) | `I`, then `A` / `D` or `←` / `→` | D-Pad Down, then Left / Right |
| Backpack (`背包`) | `B` *(or Pause → 背包)* | `LT` *(or Pause → 背包, first rest tile)* |
| Pause / Travel Folio / Achievements / Cancel | `Esc` | `Start` / `Menu` |

Prompts follow your last input device. Change the primary bindings in **Keybind Settings** and the stick deadzone in **Gamepad Settings**. **Options** includes `steady_brake`, `long_edge`, snow and room-title visibility, button hints and independent Music, Environment and Combat sliders with live preview.

</details>

<details>
<summary>Snow, swordplay, gear and the village</summary>

### Using momentum

- **Return a shot.** Face incoming ice and swing as it reaches your blade. While the gold mark lasts, swing again for a quick, stronger cut, or brake to a stop and press direction + Jump to spring away. To practice, stop beside the bell in the first mountain pass and tap it with your sword. The loose snowball is harmless. Ring the bell at speed for the separate Snowflow challenge.
- **Slip past a turret.** A returned shot that hits an ice turret freezes it for 2.4 seconds. Ski through while its lens is iced shut, or stay close and strike. As the blue fades, the turret wakes and starts reloading.
- **Carry speed into a stop.** Skiing past **60%** and **85%** of top speed builds two tiers of Snowflow, empowering melee strikes. Brake on the ground at either tier and a gold mark holds beneath the momentum gauge for **0.78 seconds** (extendable via `long_edge` in Options). Swing to spend that speed on one boosted cut, or brake to a catch and press direction + Jump for an **edge spring**—trading the stored strike for horizontal reach.
- **Read the snow.** Powder slows a fast descent, packed sled tracks carry speed uphill, and a wind lip rewards a timed jump. On bare ice, coast until you learn **Parallel Skiing** (`平行式`), which lets you brake gradually on ice and stop immediately on snow. **Carving** (`卡宾`) adds an ice stop and a momentum-preserving dash.
- **Choose the high line.** **Back Flip** (`后空翻`) adds a second jump for upper archives and flag runs. **Ice Blade** (`冰刃`) gives you a ranged frost slash, upgraded to dual diagonal blades with Nightglow Goggles.
- **Tactile motion & weighty sword contact (`BladeImpact` & `RiderImpact`).** The knight's optical-flow motion atlas adds collar-smoothed transitions (`RiderBend.gdshader`), carved turns, rolling cuts, landing absorption, and animated winch haul cords (`WinchHandle.gdshader`). The 14-frame sword swing keeps blade ribbon and hitbox on one clock, resolving distinct follow-through poses and sound layers for clean cuts, armour rebounds, **counter-strikes** (`见招还招`) during a lockkeeper's recovery window, and **posture breaks** (`断势`). Timed swings can also **deflect incoming ice projectiles back at patrols and bosses** (`原路奉还`) or cleave two foes in one stroke (`一笔两划`).

### Back in the village

- **Two-way home loop.** The cabin door opens directly onto the foothill village street and the village smith (`铁匠`) both before the climb and after the summit—bring alpine parts home for refits, forge heirloom cabin bells (`Heirloom`), and return after the final lock to find warm soup, responsive villagers whose dialogue tracks your progress, lit station lamps along the signal wire, and—on the deepest ending—an aurora sky and a tripod camera waiting beside the stove.
- **Workshops & tailored gear.** Visit the **Pack-Sled Merchant** (`驮橇行商`) and **Wind-Snow Shed** (`风雪工棚`) in Starfrost Glacier, the **Leeward Artisan Shed** (`避风匠棚`) in Windbreak Ridge, late-act trail benches, and the village **Smith** (`铁匠`). Equip the **Alpine Patrol Helmet** (`巡山雪盔`), stitch three mountain fabrics (`烘袋绒`, `暖铜线`, `星纹风布`) into the **Starweave Suit** (`星纹雪服`), fit the **Brightglass Lens** (`明光镜片`) to craft **Nightglow Goggles** (`照夜雪镜`), upgrade from **First-Track Skis** (`初行双板`) to **Windrider Skis** (`乘风双板`), and collect thirteen parts (`松脂蜡`, `暖帽绒`, `透晶片`, `织银衬`) for four ski refits and two each for helmet, goggles and suit. The last two ski refits cost two wax cakes and 90 gold, then three cakes and 150 gold. There are also three permanent Summit Workshop fittings (`帆骨尾翼`, `水轮悬衬`, `校星镜片`).
- **Focused field tools.**
  - **`I` — Field Kit (`徽记 · 雪具 · 招式`).** Inspect equipped **Snow Oaths**, worn gear stats, and live technique previews. Choose from fifteen brooches across three disciplines. The clasp starts with three sockets and gains one per new act and at levels 5 and 10. Two hidden clasps raise the maximum from nine to eleven.
  - **Side trails.** Unlock each of the 40 guarded purses by defeating its sentry or landing a sword hit from behind. All 14 hidden lockboxes have a twin-bell puzzle you can read by bell size and brass studs, even with the sound off. At nine of them you can also stay on your skis and strike a row of hanging bells in either direction.
  - **`B` — Backpack (`背包`).** Only what you are currently carrying—gold, counted refit materials, unsewn fabrics, trail fragments, undelivered mailbags, and keepsakes. Delivering an item or fitting a part removes it from the pack while preserving its entry in your permanent **43-item Keepsakes** ledger (`山路拾遗`, inside the pause folio).
  - **Camps & 5 Save Slots.** Resting at a camp heals, refreshes Oaths, swaps unlockable cosmetic appearances (`晨曦` / `霜白` hair from five trail fragments, plus the permanent commemorative **`北岭红围巾`** scarf earned on the deepest ending), and writes to the active slot. Lockkeeper victories save automatically and raise the level cap from 3 → 5 → 7 → 10 with excess XP carried over.

| Foothill Village at dawn | At the artisan bench |
| :---: | :---: |
| ![Morning sunlight across the snow-roofed foothill village, red bell arch, and smith courtyard](images/foothill-village.webp) | ![The ski artisan inspecting worn gear alongside available refit materials](images/ski-artisan.webp) |
| Step straight out of the cabin onto the village street and smith's yard before heading up the pass. | Bring alpine parts to the village smith or alpine workshops to refit skis, helmet, goggles, and suit. |

### The Bell Chronicle

- **Read at your own pace.** A glass plate develops in the corner while you ski. Open the journal during the preview to turn straight to that page, or leave it marked for later. A stitched volume can tell a different story from the receipt or ledger that helped you piece it together.
- **Bell Chronicle (`回铃手记`, `N`).** Binds **72 numbered pages** into six fixed-order volumes (*半颗星*, *比药箱重一点*, *反针*, *空的半拍*, *换班的人*, *两碗汤*) regardless of discovery order. Connecting key threads stitches each volume into an illustrated two-page spread; binding all 72 pages unlocks a seventh colophon spread (*折角里的回执*, also inspectable directly on the cabin table). Ringing the twin saddle bells—or composing your own melody along Moon Traverse (`RimSong`)—sends live light-and-chime replies down the village signal wire and updates your village letter in place.
- **23 Mountain Achievements (`雪山成就`).** Tracked across all five save slots in a **two-page** enamel-badge folio accessible from both the Main Menu and Pause Menu. Page 1 covers *Lockkeepers & Homecoming*, *Mountain Collection*, *Technique & Circuits*, and five *Hidden Echoes*; Page 2 (*归途余韵*) adds three secret endgame medals (*灯火连山*, *白夜尽头*, *第六张底片*) alongside a live 100% completion checklist across rooms, pages, oaths, refits, techniques, and world objects.

</details>

<details>
<summary>Lockkeepers, patrols and the three endings (story spoilers)</summary>

- **Four multi-phase lockkeepers, zero boss HUD.** Fight **Lan Zhao** (`星霜冰窟`), **Wind Sorcerer Herzen** (`风眼礼堂`, frost-stepping staff caster conjuring ice spires and gale blades), **Orma** (`铸锁炉心`), and the **Snow King** (`无冠圣堂`) in painted chambers with no boss health bar and no floating arrow hints. Read planted turns, frost gathers, staff stances, and steel-clash timing directly off the floor. A defeat sets you back outside the chamber door without moving camp. Victory unveils new techniques and passes a brief, non-blocking village-lettering echo (`TrailVoice`) across the snow.
- **Broken-crown rematches & a three-form hidden climax.** After clearing the summit, the broken crown in **Crownless Sanctum** (`无冠圣堂`) stays open for optional rematches (`再试一程`) so one save can pursue every ending. Bringing the mountain's deeper threads together opens the rift behind the final duel into **White Night Echo** (`白夜回响`)—a three-form, score-synced storm encounter that shifts from mirrored skis to an amalgamated belltower and finally an awakened mountain core whose ice shell must be shattered by deflecting its own frost blades. You can leave the rift open, go home, and return later. After a defeat, the broken crown takes you straight back to the storm.
- **19 regular patrols, 5 regional elites, and an optional forge duel.** The five acts field **3 / 4 / 5 / 5 / 4** regular enemy species (only two cross into a neighboring act), five persistent elites (including three Summit Workshop guardians), and an optional duel against the **Bronze Cantor** in the Ice Cave's Bronze Choir (with a chamber retry point and nearby artisan bench).
- **Three progressive endings (`SummitFate`).** Finishing the main climb brings **First Dawn** (`第一束晨光`). Returning to stitch the chronicle volumes, light all five station return lamps, and ring both saddle bells unlocks a deeper **Lamps Across the Ridge** (`灯火连山`) homecoming; uniting all five photographic glass plates and the mountain's memorial records opens the hidden **White Night Echo** climax, an aurora descent, and **The Sixth Negative** (`第六张底片`)—with subtle in-world clues from villagers, the broken crown, and the achievement ledger pointing toward unfinished threads without spoiling the story.

![The knight facing Ice Lynx Lan Zhao inside the painted Starfrost Vault without a boss HUD](images/star-vault-lynx.webp)

<sub>First lockkeeper <strong>Lan Zhao</strong> inside <strong>Starfrost Vault</strong> (<code>星霜冰窟</code>): low rushes sweep the floor, arcing pounces threaten only on descent, and every opening is read from posture and snow spray.</sub>

</details>

<a id="maps"></a>
## The mountain

Hold `Tab` for a quick look at your tracks. Press `M` to compare elevations. On a switchback, gold marks the snow under your skis and blue shows the other levels you’ve visited. Select a name or a stop on the regional map to trace a known, open route in gold. When you inspect a locked passage with the `需要招式` filter, the highlight stops at the lock.

<details>
<summary>Reading the pocket map and elevation atlas</summary>

Each save records explored snow in `96×72` world cells. Reuniting the early sled letters widens your charting brush while wearing goggles. **Visited-only sketching (`ChartPlaces`)** stamps camps, sheds, cave mouths, and chambers only after you reach them—keeping the chart free of enemy radar or item checklists.

- **Hold-to-Peek Pocket Map (`Hold Tab` / `Hold R3`).** Unfolds a dark topographic survey sheet in the upper right without pausing, showing inked snowlines, your rider marker, a fading ski trail, and visited marks. Release to clear.
- **Side-Elevation Mountain Atlas (`M` / `Back`).** Zoom out from the snow (`雪道`) to the region (`区域`), then to the mountain (`全山`) and any paper maps you own (`纸图`). Hover over a paired cave mouth to preview the far side. Click to inspect that landing. Tap `Tab` / `R3` on the regional map to return to the skier and keep your bookmark. The **Pathfinding Bell** (`寻路铃`) sketches one room ahead without naming it or spoiling its contents.

When you carry a part, the map marks its handoff point if you’ve visited it. The mark disappears once the part is fitted. On a parcel run, click the task caption to inspect a known stop that still needs work. See [map controls](#controls) for panning, zoom and cave inspection.

![Starfrost Glacier with a gold route from the skier at Melt Camp to the bookmarked pass](images/region-map.webp)

<sub>In-engine Starfrost Glacier chart (expanded for demonstration) connecting Melt Camp, Weighbridge, East Cirque, Survey Balloon station, and Starfrost Vault.</sub>

</details>

<details>
<summary>Five regions, their lockkeepers and the routes between them</summary>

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

</details>

<a id="five-act-switchbacks"></a>
### Switchbacks and the village album

Send a parcel down from each circuit to help a child build a sled. Five hidden rooms also have switchbacks that lead to a tool and a keepsake. You can use the tool or pick up the keepsake first. Pair each keepsake with a photograph at the village drying rack to uncover a memory.

Look for a short cord beside the ski tracks at a turn. A raised end points to a jump. A hanging end marks a drop you can ski off. On the map, the ledge under your skis glows gold. Select a photograph in the Bell Chronicle and press the brake button to see what you left behind.

<details>
<summary><strong>五幕山路更新 · 展开查看走法与物件对照（含探索提示）</strong></summary>

**沿路寄件。** 每一幕都有一件东西可以寄回村。先拿物件或先办当地的事都行。比如在旧磅道，松闸只能放下铜轮，还得让矿车过磅。回村按 **F** 看小橇上的纸条，五件齐了就能试橇。

**循着底片找旧物。** 五间隐藏房共添了 19 段可滑雪面。站稳后按 **F**，装置和旧物各记一步。先拿到回邮戳也没关系，沿右侧滑下两层，就能在长木台上找到印泥。

**认折返点。** 绳头扬起来就顺着它跳，垂在雪沿外就滑下去。在封炉配重窖，第一处从右沿滑出，落稳后换向，从左沿滑下第二层。做完一边的事，另一边的绳结会亮起暖光。

**看脚下的高度。** 按住 **Tab** 看随身图，按 **M** 打开地图。雪道上，金线是脚下这一层，青线是已探过的其他折返段。切到区域图，点地名就能看路线。看远了，轻按 **Tab** 或点右上角的骑士头像回到脚下，夹签会保留。

![从左到右依次是回邮戳、红绳结、小风带、杯底拓片和背带扣](assets/sprites/afterlight_details.svg)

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

<details>
<summary>Side trails and hidden layers</summary>

- **Two lines down the same slope.** Across the five circuits, 59 rooms follow the main ridge and 159 branch off it. Many have an upper crossing and a lower run. Take the high bridge over fractured ice, catch the wind in an abbey sail, or cut a crystal to light the way beneath the foundry hammers. Miss a jump and you can keep skiing below.
- **Five Outlying Circuits (`ForestPost`, `RimeWorks`, `WindAbbey`, `ChimeFault`, `MoonTraverse`).** Each act loops into a full mountain circuit—the Cedar Post Road (with timber runout buffers, uphill climb-carry bells, and optional `MailRelay` pouches), Glacier Aqueduct (with glass gauge columns and sluice valves), Windwheel Abbey (with paired landmarks and spindle vane recovery), Under-Shaft Chime Fault, and Crescent Moon Traverse—with its own architecture, regional patrols, 15 excursion trials, and photographic glass plates.
- **Behind the Trail (`RescuePassage` & `BackMountain`).** Beside each act's rescue bell sits a recessed mountain arch (`F` on the ground) hiding an interior mechanism (sorting racks, thawing pipes, storm sails, acoustic shaft, watchtower telescope), a one-way shortcut latch, a witness letter, and a back-mountain keepsake.
- **Mountain Wells & Summit Workshops (`MountainWell` & `SummitWorkshop`).** Ride an updraft through windmill beams, a hoist behind frozen falls, or a moonlit arcade to reach three elite-guarded workshops awarding refit materials and permanent fittings.
- **Late Compass Flag Runs (`FlagRun`).** Two aerial pennant courses (`回风旗谷`, `悬星旗脊`) guard the late chambers. Missing a gap resets cleanly to the last blue flag without losing health; clearing each run earns a permanent compass (`领滑罗盘` / `归途罗盘`) and unlocks a surface return bypass (catching overshoots cleanly at earned bells).
- **Cross-Divide Corridors (`PackTraverse` & `NorthTraverse`).** Link all five acts through home-opened saddle stations, uniting the high roads directly once the sun and moon survey plates are returned.

![The red-and-cream Survey Balloon waiting on the glacier cliff edge above the mist](images/glacier-balloon.webp)

<sub>The <strong>Survey Balloon</strong> at <code>探空台</code> lifts the knight into the cloud weather station above Starfrost Glacier, opening the aerial Haul Gallery and one of the mountain's five glass plates.</sub>

| Act I · Mail Viaduct | Act II · Glacier Weighbridge |
| :---: | :---: |
| ![The knight carving across the snow-covered posthouse roof beneath towering masonry viaduct arches and sunrise peaks](images/mail-viaduct.webp) | ![The knight carving down a glacier ramp beneath translucent cyan ice and a giant brass weighbridge dial](images/glacier-ice.webp) |
| Stone viaduct arches and pine-lined roofs overlooking the sunrise valley. | Translucent blue glacier overhangs, weighbridge mechanics, and low-friction ice slopes. |

| Act III · Frozen Survey Lake | Act V · Alpenglow Summit Descent |
| :---: | :---: |
| ![The knight skiing across cracked turquoise highland lake ice past a timber windmill wheelhouse and trestle piers](images/survey-lake.webp) | ![The knight carving beneath a timber bridge and natural stone arch under green auroras and alpenglow peaks](images/summit-descent.webp) |
| Cracked highland lake ice, timber wheelhouses, and storm-swept mountain ridges. | Soaring snowbridges, timber decks, and aurora-lit peaks along the summit descent. |

</details>

## Screenshots

| Act IV · Deepwell Ice Cave | Act V · Crown Summit & Aurora |
| :---: | :---: |
| ![The knight skiing through a dark glacial cavern illuminated by a glowing blue lantern and frost formations](images/ice-cave.webp) | ![The knight carving past a moon-crested stone archway beneath green auroras and alpenglow ruins](images/snowy-peak.webp) |
| Deep sapphire caverns lit by blue lanterns and Nightglow Goggles. | High-altitude lunar ruins, sweeping auroras, and ridge patrols. |

| Windwheel Abbey Circuit | Moon Traverse Circuit |
| :---: | :---: |
| ![The knight carving past a lantern-lit stone archway and towering cyan glacier spire in mountain mist](images/wind-abbey.webp) | ![The knight carving through the Moon Traverse circuit under a crescent moon, aurora, and shooting star](images/moon-traverse.webp) |
| Mist-veiled stone arches and glacier spires along the Windwheel Abbey circuit. | Crescent moon, aurora skies, and shooting stars across the Moon Traverse circuit. |

<details>
<summary>See the pocket map, lockkeeper duels and equipment screens (late-game spoilers)</summary>

| East Cirque · Pocket Map | Wind-Eye Chapel · Herzen |
| :---: | :---: |
| ![The knight at the painted East Cirque expedition tent with the dark pocket map open](images/cirque-pocket-map.webp) | ![The knight inside the vaulted stone Wind-Eye Chapel](images/wind-chapel-guard.webp) |
| Hold `Tab` to glance at inked slopes and visited marks. Release to stow. | Vaulted stone chapel duel without HUD bars. |

| Chain Crucible · Orma | Crownless Sanctum · Snow King |
| :---: | :---: |
| ![The knight facing Orma beneath the giant chain drum in the Chain Crucible](images/chain-crucible-giant.webp) | ![The knight facing the Snow King in the Crownless Sanctum above an astrolabe ice floor](images/crown-sanctum-king.webp) |
| Subterranean chain drum, iron floor, and sweeping tether strikes. | Broken hanging crown and engraved astrolabe beneath the summit ice. |

| Snow Oath Brooch Clasp | Mountain Achievements |
| :---: | :---: |
| ![Snow Oath menu showing nine gilded brooches in three discipline rows and the top slot clasp](images/snow-oath-clasp.webp) | ![Enamel achievement folio showing earned badges with the first lockkeeper selected and secret echoes sealed](images/summit-medals.webp) |
| Fifteen brooches across Control, Melee, and Exploration. Three are held by optional sentinels on side trails. | Twenty-three enamel medals across two pages, tracked across all five save slots. |

</details>

<details>
<summary><strong>Character Action Reference Artwork</strong></summary>

![The heroine's standing, skiing, braking, jumping, and combat poses](images/heroine-actions.png)

*Action reference sheet (not a gameplay screenshot). The runtime rider uses an optical-flow 60-frame motion atlas (`alpine_rider_motion.webp`) paired with collar/wrist motion smoothing (`RiderBend.gdshader`), slope-reactive procedural twin skis (`TwinSkis.gd`), blade-tip slash ribbons, an unlockable dawn-blonde hair appearance, and the commemorative red scarf (`NorthScarf.gd`).*

</details>

## Soundtrack

The game pairs **27 Vorbis tracks and transition cues** with **25 WAV effects**. Preview the Music, Environment and Combat sliders (`音乐 / 环境 / 招式`) in Options.

The mix leaves room for ski edges and bells. Each act has a second arrangement for side trails that shares the downbeat with the main theme. During a duel, the two arrangements crossfade mid-phrase.

<details>
<summary>Regional tracks and encounter music</summary>

| Location / Scene | Exploration & Atmosphere |
| --- | --- |
| Main Menu & Cabin | [Before the First Run](assets/sounds/music/main_menu.ogg) — a three-note piano call that follows you up the mountain |
| Homecoming Village, Victory & Hearth | [Hearth](assets/sounds/music/hearth.ogg) — solo piano in the warm lower register once you bring the mountain home |
| Northridge Pass | [First Tracks](assets/sounds/music/snow_entrance.ogg) · piano and harp in 6/8. On [A Folded Letter](assets/sounds/music/snow_entrance_side.ogg), a folk harp answers the rising figure on the way down. |
| Starfrost Glacier | [Sounding Ice](assets/sounds/music/glacier_maze.ogg) · a harp call with soft mallets below it. [Under Glass](assets/sounds/music/glacier_maze_side.ogg) turns the same crossing into a piano syncopation. |
| Windbreak Ridge | [Lee of the Ridge](assets/sounds/music/blizzard.ogg) · a bass recorder takes a breath between phrases. [Loose Sails](assets/sounds/music/blizzard_side.ogg) catches the other two beats on plucked strings. |
| Deepwell Ice Cave | [Under the Lamp](assets/sounds/music/ice_cave.ogg) · marimba in groups of three and two. A low piano trades places with the wooden bars on [The Counterweight](assets/sounds/music/ice_cave_side.ogg). |
| Crown Summit | [Last Ascent](assets/sounds/music/snowy_peak.ogg) · the piano climbs in minor. On [The Other Horizon](assets/sounds/music/snowy_peak_side.ogg) the harp recalls the cabin theme over the same bass. |

### Encounters

| Encounter | Phase I | Phase II / Rising |
| --- | --- | --- |
| Lan Zhao | [Beneath the Ice](assets/sounds/music/starfrost.ogg) — viola leaning a semitone above bass; clipped plucks go silent before the lunge | [Closing Distance](assets/sounds/music/starfrost_rise.ogg) — tremolo strings and low toms closing in without accelerating |
| Herzen | [Break the White Lock](assets/sounds/music/keepers.ogg) — twin-guitar alpine rocker | [Shieldbreak](assets/sounds/music/keepers_rise.ogg) — harmonized lead over double kicks |
| Orma | [Diehammer](assets/sounds/music/diehammer.ogg) — five-beat forge pulse lifting and dropping the hammer | [The Second Stroke](assets/sounds/music/diehammer_rise.ogg) — muted guitar and metallic cross-accents |
| Snow King | [The Weight of the Crown](assets/sounds/music/crownless.ogg) — low D beneath organ, cello, and timpani | [White Reign](assets/sounds/music/crownless_rise.ogg) — the same slow tread under distorted guitars, choir, and running strings |
| White Night Echo *(Secret)* | [White Night](assets/sounds/music/white_night.ogg) — mirrored storm theme locked to phase transitions | [White Night Rise](assets/sounds/music/white_night_rise.ogg) — tempest climax paired with 5 synced cues ([peal](assets/sounds/music/white_night_peal.ogg), [inhale](assets/sounds/music/white_night_inhale.ogg), [fault](assets/sounds/music/white_night_fault.ogg), [facet](assets/sounds/music/white_night_facet.ogg), [daybreak coda](assets/sounds/music/white_night_daybreak.ogg)) |

</details>

The menu and exploration cues combine [VCSL](https://github.com/sgossner/VCSL) instruments with synthesized resonance (`render_score.py`, `trail_variations.py`, `trail_atmospheres.py`). Guardian cues use S. Christian Collins' [GeneralUser GS](https://www.schristiancollins.com/generaluser.php) via FluidSynth (`render_feature_music.py`). The WAV effects, from ski edges to the seven sword-contact layers, are generated deterministically by `build_audio_assets.py`.

<a id="architecture"></a>
## Development

[`project.godot`](project.godot) is at the repository root. Open the project here and run commands from this directory.

**Updating an older checkout?** After pulling, check any leftover `game/` directory for local artwork, settings and exports. Back it up outside the project before opening Godot. If you keep it in place, add an empty `game/.gdignore` so the editor skips it. Open the root `project.godot` to resume work.

- [Scenes](scenes) and [scripts](scripts) define the [maps](scenes/maps), [switchbacks](scripts/patrol), [player](scripts/player) and [interface](scripts/ui).
- [Autoloads](autoload) handle saves, input, travel and sound. [Assets](assets) contains in-game art and audio. [Images](images) contains the gallery above and the [knight portrait](images/knight-portrait.png).
- [Tests](tests) contains headless scenes. [Tools](tools) includes the [campaign runner](tools/verify_campaign.py) and export checks.

[GitHub Actions](.github/workflows/checks.yml) runs one [lightweight check](tools/check_repo.py) on pull requests and pushes to `main`. It checks Godot resource paths against Git with exact case, along with JSON, Python syntax and local README links. To run it locally, use Python 3.10 or newer in a Git checkout. Stage new files first.

```sh
python3 tools/check_repo.py
```

<details>
<summary>Run a Godot suite</summary>

Use Python 3 and put Godot on `PATH`. Install `uv` or provide `fonttools==4.63.0` in the Python environment for the font checks. The runner imports a clean copy of Git-tracked files and gives each case its own temporary save profile.

Stage newly added runtime assets before running `verify_campaign.py`, since the runner intentionally excludes untracked files so missing assets cannot be masked by local caches.

Start with the suite closest to your change. Pass `--godot /path/to/godot` to use a specific executable.

```sh
python3 tools/verify_campaign.py --suite switchbacks # Landings, turn cues, map layers and keepsakes
python3 tools/verify_campaign.py --suite flow      # Saves, gates, folio, pack, refits, circuits, journeys
python3 tools/verify_campaign.py --suite animation # Movement, sword impacts, patrols, workshops, audio
python3 tools/verify_campaign.py --suite audio     # Audio cues, keeper chambers, retries, score exit
python3 tools/verify_campaign.py                   # All scenes and input, route and frame-rate variants
```

</details>

<details>
<summary>What the campaign suites exercise</summary>

- **Title and saves.** [TitleNavigationAudit](tests/TitleNavigationAudit.gd) exercises the title, journey book and corner controls with keyboard, mouse and simulated gamepad input. [CampaignLifecycleAudit](tests/CampaignLifecycleAudit.gd) checks interrupted restarts, changes while the book is open and resuming after the ending.
- **Switchbacks and the village album.** [PrintSlopeAudit](tests/PrintSlopeAudit.gd) skis the five routes with two sets of gear. [OutcropAudit](tests/OutcropAudit.gd) checks the rock below the snow. [AfterlightAudit](tests/AfterlightAudit.gd) exercises both interaction orders with keyboard and simulated controller input. [AfterlightAlbumAudit](tests/AfterlightAlbumAudit.gd) checks all 1,024 combinations of plates and keepsakes. It also checks that closing the album after a controller remap leaves the rider at rest.
- **Returning by a different route.** [PrintCircuitAudit](tests/PrintCircuitAudit.gd) enters through the actual doors and skis back out. [IceReadAudit](tests/IceReadAudit.gd) and [MoonFanAudit](tests/MoonFanAudit.gd) cover the glacial crossings and summit landings. [PrintMapAudit](tests/PrintMapAudit.gd) checks that unexplored layers stay hidden. [PlateRibbonAudit](tests/PlateRibbonAudit.gd) and [VillageEchoesAudit](tests/VillageEchoesAudit.gd) follow the same discoveries into the journal and village.
- **Reading the clocks.** Journey logs report elapsed, playable and moving or combat time. They help compare routes between builds. A shorter run can pass. The optional new-save playtest report records the player's actual level and purchases at the time of the snapshot.
- **Routes and reading.** `HighLineAudit` checks the high and low approaches across all five circuits. `BellRunAudit` plays each moving bell puzzle in both directions. `JournalImprintAudit` checks plate previews, unread order, and opening the right page at 8, 60, and 120 FPS. Each input or frame-rate variant counts as a separate run in the final tally.
- **Full-campaign & endgame journeys.** `HomecomingAudit` (gamepad, keyboard, and chamber rematches), `GrandTourAudit`, `WhiteNightAudit`, and `HearthAudit` drive a fresh slot from the cabin through all 371 rooms, 72 chronicle pages, 23 achievements, both flag runs, the Bronze Cantor, all five glass plates, all three ending tiers, the three-form White Night climax, and the aurora cabin shutter.
- **Edition, post-road & frame-rate checks.** `BellChronicleAudit` checks legacy save display compatibility, stitched spreads, and dual village-bell replies across 8, 60, and 120 FPS; `PostRunAudit` checks continuous and resumed runs across the opening post road and glacier locks at 8 and 60 FPS; `PackLedgerAudit` and `RefitJourneyAudit` verify backpack accounting, two-way home visits, and artisan refits; `WindPaceAudit` verifies identical ski trajectories across 30, 60, and 120 FPS; `CourseRunAudit` validates takeoff momentum and edge springs across keyboard, D-pad, and partial analog stick at 8 and 60 FPS.
- **Combat & roster animation checks.** The animation suite samples all 19 patrol species, five regional elites, four lockkeepers, and the White Night tempest in their native terrain—verifying sword impacts, follow-through replies, reflected ice balls, posture breaks, recovery frames, and three-bus audio cues.
- **Contact and save checks.** `BodyContactAudit` checks 30 encounter types and verifies helmet absorption, lost health and overkill on a lethal impact. `CampaignLifecycleAudit` covers corrupt slots, interrupted saves and checkpoint recovery across locked regions.

</details>

<details>
<summary>Verify an export and preview the Web build</summary>

Run [`verify_release.gd`](tools/verify_release.gd) from an empty directory with the absolute path to a `.pck` file. This keeps the source assets out of the pack lookup.

For isolated WebGL previews you’ll need the matching Godot export templates, Node.js, `playwright-core` and Chrome. The preview tool exports each requested map from a temporary project and checks the pack before taking screenshots.

```bash
node tools/preview_web.cjs /tmp/ski-preview TestMap GlacierMaze
```

</details>

<details>
<summary>Asset tools and local reports</summary>

- **Music & audio (`render_score.py`, `render_feature_music.py`, `trail_variations.py`, `trail_atmospheres.py`, `build_audio_assets.py`).** Build all 27 `.ogg` tracks/stingers and 25 `.wav` foley/combat assets.
- **Typography.** `build_heading_font.py` builds `MaShanZheng-Chapters.ttf` with custom `瞭`, `·` and `→` glyphs. `build_text_font.py` builds `NotoSansSC-Trail.otf`. [`build_menu_font.py`](tools/build_menu_font.py) builds the Latin and numeric subset from Noto Serif CJK SC Regular 2.003. [TrailText.tres](assets/fonts/TrailText.tres) selects the typeface for each script in a mixed line. The campaign runner checks all three subsets offline before importing the game.
- **Web.** [`mountain.html`](tools/export/mountain.html) handles the loading screen and Web Audio sample cleanup. The trial export does not install an offline service worker.
- **Atlases (`pack_rider_motion.py`, `pack_vault_lynx.py`, `pack_patrol_sentry.py`, `pack_alpine_cast.py`, `build_generated_atlases.py`).** Build OpenCV DIS optical-flow motion atlases, boot-pivot registrations, terrain strata, and foreground sheets.
- **Local playtest telemetry (`PlaytestTelemetry`).** Debug and `playtest` builds write session reports and contact totals under `user://playtests`. Standard release builds skip these reports.

</details>

The game uses [`MaShanZheng-Chapters.ttf`](assets/fonts/LICENSE.MaShanZheng.txt) for Chinese lettering, [`SkiKnight-Menu.otf`](assets/fonts/LICENSE.noto-cjk.txt) for Latin text and numbers, and [`NotoSansSC-Trail.otf`](assets/fonts/LICENSE.noto-cjk.txt) for characters missing from the brush font in older saves.

The title screen links to this repository using the [GitHub Invertocat](https://brand.github.com/foundations/logo), a trademark of GitHub, Inc.

**[Read the SKI KNIGHT dev journal on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
