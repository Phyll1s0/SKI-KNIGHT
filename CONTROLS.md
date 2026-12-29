# Controls and first turns

[SKI KNIGHT](README.md) · [Mountain](MOUNTAIN.md) · [Soundtrack](SOUNDTRACK.md) · [Development](DEVELOPMENT.md)

## Start in the cabin

Choose an empty slot to start a new journey. Selecting an occupied slot shows it on the main menu. Choose **Continue** to pick up that journey, or cancel the replacement prompt to keep the existing save.

Use the door to reach the village. On the first slope, build some speed, hold the brake until the skis catch, then jump in the direction you want to go. Rest at a camp to heal and save in the active slot.

## Skiing and combat

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Move | `A` / `D` *(or `←` / `→`)* | Left Stick / D-Pad |
| Jump / Double Jump | `Space` *(or `W` / `↑`)* | `A` |
| Brake / Carving Dash (hold direction) | `S` *(or `↓`)* | `RT` or `L3` |
| Edge Spring | Hold `S` to a stop at speed, then `A` or `D` + `Space` | Hold `RT` or `L3` to a stop, then direction + `A` |
| Melee Attack (ground or aerial) | `J` | `X` |
| Technique (`招式`, Ice Blade) | `K` | `Y` |
| Interact / Enter Arch / Board Balloon / Home Door | `F` | `B` |

## Reading the mountain

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Glance at Pocket Map | Hold `Tab` | Hold `R3` *(Right Stick Press)* |
| Regional Elevation Atlas | `M` | `Back` / `View` |
| Pan a zoomed map | Drag or `Shift` + arrows | Right Stick |
| Inspect rooms / follow a paired cave | Arrows / `F` or click the entrance | D-Pad / `X` |
| Cycle Atlas Filters | `Enter` | `A` |
| Zoom Map | `=` / `-` *(or scroll)* | `LB` / `RB` |

Compare the elevation of your tracks with the landing above or below you. The [map guide](MOUNTAIN.md#maps) explains which parts of the snow you can see and how to follow a cave.

## Journal and gear

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Bell Chronicle (`回铃手记`) / Turn Pages | `N`, then `←` / `→` or `PgUp` / `PgDn` | D-Pad Up, then Left / Right or `LB` / `RB` |
| Chronicle — read / pin / show origin / play chimes | `J` / `K` / `M` / `S` | `X` / `Y` / `Back` / `L3` or `RT` |
| Fold or unfold a return note on a photograph | `S` or click the note | `L3` or `RT` |
| Field Kit (`徽记 · 雪具 · 招式`) | `I`, then `A` / `D` or `←` / `→` | D-Pad Down, then Left / Right |
| Backpack (`背包`) | `B` *(or Pause → 背包)* | `LT` *(or Pause → 背包, first rest tile)* |
| Pause / Travel Folio / Achievements / Cancel | `Esc` | `Start` / `Menu` |

Prompts follow your last input device. Change the primary bindings in **Keybind Settings** and the stick deadzone in **Gamepad Settings**. **Options** includes `steady_brake`, `long_edge`, snow and room-title visibility, button hints and independent Music, Environment and Combat sliders with live preview.

<a id="gameplay"></a>
## Using momentum

- **Carry speed into a stop.** Skiing past **60%** and **85%** of top speed builds two tiers of Snowflow, empowering melee strikes. Brake on the ground at either tier and a gold mark holds beneath the momentum gauge for **0.78 seconds** (extendable via `long_edge` in Options). Swing to spend that speed on one boosted cut, or brake to a catch and press direction + Jump for an **edge spring**—trading the stored strike for horizontal reach.
- **Read the snow.** Powder slows a fast descent, packed sled tracks carry speed uphill, and a wind lip rewards a timed jump. On bare ice, coast until you learn **Parallel Skiing** (`平行式`), which lets you brake gradually on ice and stop immediately on snow. **Carving** (`卡宾`) adds an ice stop and a momentum-preserving dash.
- **Choose the high line.** **Back Flip** (`后空翻`) adds a second jump for upper archives and flag runs. **Ice Blade** (`冰刃`) gives you a ranged frost slash, upgraded to dual diagonal blades with Nightglow Goggles.
- **Tactile motion & weighty sword contact (`BladeImpact` & `RiderImpact`).** The knight's optical-flow motion atlas adds collar-smoothed transitions (`RiderBend.gdshader`), carved turns, rolling cuts, landing absorption, and animated winch haul cords (`WinchHandle.gdshader`). The 14-frame sword swing keeps blade ribbon and hitbox on one clock, resolving distinct follow-through poses and sound layers for clean cuts, armour rebounds, **counter-strikes** (`见招还招`) during a lockkeeper's recovery window, and **posture breaks** (`断势`). Timed swings can also **deflect incoming ice projectiles back at patrols and bosses** (`原路奉还`) or cleave two foes in one stroke (`一笔两划`).

## Back in the village

- **Two-way home loop.** The cabin door opens directly onto the foothill village street and the village smith (`铁匠`) both before the climb and after the summit—bring alpine parts home for refits, forge heirloom cabin bells (`Heirloom`), and return after the final lock to find warm soup, responsive villagers whose dialogue tracks your progress, lit station lamps along the signal wire, and—on the deepest ending—an aurora sky and a tripod camera waiting beside the stove.
- **Workshops & tailored gear.** Visit the **Pack-Sled Merchant** (`驮橇行商`) and **Wind-Snow Shed** (`风雪工棚`) in Starfrost Glacier, the **Leeward Artisan Shed** (`避风匠棚`) in Windbreak Ridge, late-act trail benches, and the village **Smith** (`铁匠`). Equip the **Alpine Patrol Helmet** (`巡山雪盔`), stitch three mountain fabrics (`烘袋绒`, `暖铜线`, `星纹风布`) into the **Starweave Suit** (`星纹雪服`), fit the **Brightglass Lens** (`明光镜片`) to craft **Nightglow Goggles** (`照夜雪镜`), upgrade from **First-Track Skis** (`初行双板`) to **Windrider Skis** (`乘风双板`), and collect thirteen parts (`松脂蜡`, `暖帽绒`, `透晶片`, `织银衬`) for four ski refits and two each for helmet, goggles and suit. The last two ski refits cost two wax cakes and 90 gold, then three cakes and 150 gold. There are also three permanent Summit Workshop fittings (`帆骨尾翼`, `水轮悬衬`, `校星镜片`).
- **Focused field tools.**
  - **`I` — Field Kit (`徽记 · 雪具 · 招式`).** Inspect equipped **Snow Oaths**, worn gear stats, and live technique previews. Choose from fifteen brooches across three disciplines. The clasp starts with three sockets and gains one per new act and at levels 5 and 10. Two hidden clasps raise the maximum from nine to eleven.
  - **Side trails.** Unlock each of the 40 guarded purses by defeating its sentry or landing a sword hit from behind. All 14 hidden lockboxes have a twin-bell puzzle you can read by bell size and brass studs, even with the sound off. At nine of them you can also stay on your skis and strike a row of hanging bells in either direction.
  - **`B` — Backpack (`背包`).** Only what you are currently carrying—gold, counted refit materials, unsewn fabrics, trail fragments, undelivered mailbags, and keepsakes. Delivering an item or fitting a part removes it from the pack while preserving its entry in your permanent **43-item Keepsakes** ledger (`山路拾遗`, inside the pause folio).
  - **Camps & 5 Save Slots.** Resting at a camp heals, refreshes Oaths, swaps unlockable cosmetic appearances (`晨曦` / `霜白` hair from five trail fragments, plus the permanent commemorative **`北岭红围巾`** scarf earned on the deepest ending), and writes to the active slot. Lockkeeper victories save automatically and raise the level cap from 3 → 5 → 7 → 10 with excess XP carried over.

| Foothill Village at dawn | At the artisan bench |
| :---: | :---: |
| ![Morning sunlight across the snow-roofed foothill village, red bell arch, and smith courtyard](docs/blog/images/foothill-village.webp) | ![The ski artisan inspecting worn gear alongside available refit materials](docs/blog/images/ski-artisan.webp) |
| Step straight out of the cabin onto the village street and smith's yard before heading up the pass. | Bring alpine parts to the village smith or alpine workshops to refit skis, helmet, goggles, and suit. |

## The Bell Chronicle

- **Read at your own pace.** A glass plate develops in the corner while you ski. Open the journal during the preview to turn straight to that page, or leave it marked for later. A stitched volume can tell a different story from the receipt or ledger that helped you piece it together.
- **Bell Chronicle (`回铃手记`, `N`).** Binds **72 numbered pages** into six fixed-order volumes (*半颗星*, *比药箱重一点*, *反针*, *空的半拍*, *换班的人*, *两碗汤*) regardless of discovery order. Connecting key threads stitches each volume into an illustrated two-page spread; binding all 72 pages unlocks a seventh colophon spread (*折角里的回执*, also inspectable directly on the cabin table). Ringing the twin saddle bells—or composing your own melody along Moon Traverse (`RimSong`)—sends live light-and-chime replies down the village signal wire and updates your village letter in place.
- **23 Mountain Achievements (`雪山成就`).** Tracked across all five save slots in a **two-page** enamel-badge folio accessible from both the Main Menu and Pause Menu. Page 1 covers *Lockkeepers & Homecoming*, *Mountain Collection*, *Technique & Circuits*, and five *Hidden Echoes*; Page 2 (*归途余韵*) adds three secret endgame medals (*灯火连山*, *白夜尽头*, *第六张底片*) alongside a live 100% completion checklist across rooms, pages, oaths, refits, techniques, and world objects.

<details>
<summary>Lockkeepers, patrols and the three endings (story spoilers)</summary>

- **Four multi-phase lockkeepers, zero boss HUD.** Fight **Lan Zhao** (`星霜冰窟`), **Wind Sorcerer Herzen** (`风眼礼堂`, frost-stepping staff caster conjuring ice spires and gale blades), **Orma** (`铸锁炉心`), and the **Snow King** (`无冠圣堂`) in painted chambers with no boss health bar and no floating arrow hints. Read planted turns, frost gathers, staff stances, and steel-clash timing directly off the floor. A defeat sets you back outside the chamber door without moving camp. Victory unveils new techniques and passes a brief, non-blocking village-lettering echo (`TrailVoice`) across the snow.
- **Broken-crown rematches & a three-form hidden climax.** After clearing the summit, the broken crown in **Crownless Sanctum** (`无冠圣堂`) stays open for optional rematches (`再试一程`) so one save can pursue every ending. Bringing the mountain's deeper threads together opens the rift behind the final duel into **White Night Echo** (`白夜回响`)—a three-form, score-synced storm encounter that shifts from mirrored skis to an amalgamated belltower and finally an awakened mountain core whose ice shell must be shattered by deflecting its own frost blades. You can leave the rift open, go home, and return later. After a defeat, the broken crown takes you straight back to the storm.
- **19 regular patrols, 5 regional elites, and an optional forge duel.** The five acts field **3 / 4 / 5 / 5 / 4** regular enemy species (only two cross into a neighboring act), five persistent elites (including three Summit Workshop guardians), and an optional duel against the **Bronze Cantor** in the Ice Cave's Bronze Choir (with a chamber retry point and nearby artisan bench).
- **Three progressive endings (`SummitFate`).** Finishing the main climb brings **First Dawn** (`第一束晨光`). Returning to stitch the chronicle volumes, light all five station return lamps, and ring both saddle bells unlocks a deeper **Lamps Across the Ridge** (`灯火连山`) homecoming; uniting all five photographic glass plates and the mountain's memorial records opens the hidden **White Night Echo** climax, an aurora descent, and **The Sixth Negative** (`第六张底片`)—with subtle in-world clues from villagers, the broken crown, and the achievement ledger pointing toward unfinished threads without spoiling the story.

![The knight facing Ice Lynx Lan Zhao inside the painted Starfrost Vault without a boss HUD](docs/blog/images/star-vault-lynx.webp)

<sub>First lockkeeper <strong>Lan Zhao</strong> inside <strong>Starfrost Vault</strong> (<code>星霜冰窟</code>): low rushes sweep the floor, arcing pounces threaten only on descent, and every opening is read from posture and snow spray.</sub>

</details>
