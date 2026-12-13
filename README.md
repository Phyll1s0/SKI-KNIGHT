<div align="center">

# SKI KNIGHT

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure, built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/Campaign-5%20Acts%20%2B%20Epilogue-3A7CA5" alt="Five playable acts and village epilogue">
  <img src="https://img.shields.io/badge/QA-49%20Headless%20Audits-D7A23B" alt="49 automated Godot campaign audits">
</p>

<p>
  <a href="#run">Play locally</a> &middot;
  <a href="#gameplay">Gameplay</a> &middot;
  <a href="#the-mountain">The Mountain</a> &middot;
  <a href="#maps">Maps</a> &middot;
  <a href="#screenshots">Screenshots</a> &middot;
  <a href="#controls">Controls</a> &middot;
  <a href="#architecture">Architecture</a>
</p>

<img src="docs/blog/images/mountain-at-dawn.png" alt="SKI KNIGHT mountain environment artwork at dawn" width="100%">

<sub>Project environment artwork. In-engine screenshots below.</sub>

</div>

Under the glacier, a freight bucket still runs between two abandoned loading docks. Ride it to the old press and you can take an impression of the handprint left in its die. Miss it and the lower cast beds offer another way through.

**SKI KNIGHT** (`滑雪骑士`) follows a young knight stepping out of a dawn cabin to find out why her mentor's medicine sled stopped short of the first lock. Across five painted acts—and a playable descent into the village below—the same slope can be a runway, a shortcut home, or the run-up to a sword strike.

> **First run:** Open [`game/project.godot`](game/project.godot) in **Godot 4.6+** and press **F5**. The playable build has a Simplified Chinese interface and supports keyboard, mouse, and Xbox-style controllers. [Setup instructions below.](#run)

![The knight carving across the sunlit Snow Entrance ridge on twin skis](docs/blog/images/snow-entrance.webp)

<a id="gameplay"></a>
## Gameplay

- **Carry speed into a stop.** Snowflow boosts melee strikes at 60% and 85% of top speed. Brake on the ground at either tier and a short gold line appears under the gauge. Swing within **0.78 seconds** to spend that speed on one attack. Or hold the brake until the skis catch, then press a direction and Jump together for an **edge spring**. It trades the stored strike for distance, not extra height. Try it on the roof of the Snow Shed.
- **Unlock four alpine techniques.** Progress through the locks and side routes to earn **Parallel Skiing** (higher speed, instant snow braking, steeper slopes), **Ice Blade** (ranged frost slash, upgraded to dual diagonal blades with Lv.2 Goggles), **Back Flip** (double jump for high archives and observatories), and **Carving** (all-surface braking and a momentum-preserving carving dash).
- **Learn the mountain's patrols.** The five acts have **3 / 4 / 5 / 5 / 4** regular enemy types and one distinct elite each. Only two of the 19 patrol species cross into a neighboring act. Brace against a kite's downdraft, jump a moving crest of ice, or catch a spellcaster before she vanishes. Follow the mark in the snow, not the silhouette she leaves behind.
- **Read the fight and recover cleanly.** Four multi-phase lockkeepers guard their own chambers. A narrow health bar turns amber in phase two. The knight's 14-frame swing keeps the blade trail and hitbox on the same clock. Glancing pellets leave your swing intact; a heavy blow pushes you back, but you can brake during the stagger.
- **Take the high way back.** Beyond the lake station, two winding machines patrol the shore under a split ridge. Catch a rising gust to ski back along the arch. Deep in the foundry, an old hoist waits at the end of a listening gallery. The two trails share a signal.
- **Watch the high passes.** Switchback Scouts cut back after braking. Gale Falcons fold their wings before a close pass you can interrupt in midair. In the caves, Echo Shells send a second pulse along the snow, and a Listening Bell hunts by sound. On the summit, Crown Oracles mark the slope twice.
- **Refit gear and shape your Snow Oaths.** Find eight hidden parts to upgrade **Skis**, **Helmet**, **Goggles**, and **Suit**. At camp, choose from **9 Snow Oaths** (`雪誓徽记`) in three rows: **Control**, **Melee**, and **Exploration**. The clasp shows which of your 3–6 slots each emblem uses. Press `I` on the trail to inspect your setup.
- **Rest and regroup.** Opening a camp restores health, refreshes Oaths, and saves to the active slot. Keeper victories save before the story resumes. The three locks raise the level cap from 3 to 5, 7, and finally 10. Excess experience carries over.
- **Read the slope.** Keep pushing uphill to find your stride. A patrol collision costs health once per crossing; the Helmet absorbs 30% of contact damage. In the East Cirque, a pilot's tag hints at a way to reach a weather station above the marked trails.
- **Follow what was left behind.** Trail letters, steles, and lockkeeper archives gather in the **Story Log** (`N`). Reuniting optional rescue letters across the first two acts widens your map-charting sight while wearing Goggles; lighting five mountain stations shapes the homecoming village waiting below the summit.

![The knight facing Lan Zhao, keeper of the first lock, inside the painted Starfrost Vault](docs/blog/images/star-vault-lynx.webp)

<sub>The first lockkeeper, <strong>Ice Lynx &middot; Lan Zhao</strong>, inside the dedicated Starfrost Vault (<code>星霜冰窟</code>): low rushes sweep the floor, while arcing pounces only threaten on descent—leaving room to slip underneath.</sub>

<a id="the-mountain"></a>
## The Mountain

Continuous overscanned mountain panoramas, painted stone-and-timber architecture, slope-seated snowbank contacts, and world-anchored firn edges unite a dawn cabin, five calligraphy-titled acts, five embedded sub-regions, two cross-divide corridors, and a playable village epilogue:

| Act & Region | Landmarks & Route Structure | Lockkeeper |
| --- | --- | --- |
| **Prologue · Dawn Cabin** | Warm hearth, loft knot-sketch, and gentle first run straight onto the mountainside. | — |
| **Act I · Snow Entrance** (`雪山入口`) | Four wind pennants, a bell and the **Snow Shed** with a roof jump and a sheltered return chute, cedar valley, wind-bell shelter, lift gorge, mentor observatory, and masonry **Mail Viaduct**. | — |
| **Act II · Glacier Maze** (`冰川迷宫`) | Melt camp & travelling merchant, three low-friction ice tongues, lowerable **Glacier Weighbridge** (12-second return trial), arched first-lock porch (`第一锁门廊`), and the two-level **East Cirque** border pass. | **Ice Lynx · Lan Zhao** *(`星霜冰窟` · First Lock)* |
| **Act III · Blizzard Highlands** (`暴风雪高地`) | Cycling crosswinds, calibrated wind vane, sheltered watchtower workshop, updraft rifts, and the frozen **Survey Lake** loop patrolled by Reel Runners and Ice Calipers. | **Frozen Guard · Herzen** *(Second Lock)* |
| **Act IV · Ice Cave** (`地下冰窟`) | Darkness veil widened by braking or Lv.2 Goggles, blue entrance lantern, a buried river under iron arches, the hoist in the **Under-Ice Works**, and the **Chain Foundry** with its Boring Bells and freight bucket. | **Avalanche Giant · Orma** *(Third Lock)* |
| **Act V · Snowy Peak** (`雪山顶峰`) | Alpenglow ridge, jetstream gusts, broken-crown throne, and the post-boss **New Snow Descent** with updraft ribbons and high flag-walk back toward the valley. | **Snow King** *(The Last Gate)* |
| **Epilogue · Village** (`山脚村庄`) | Signal wire holding five station return lamps, collection memorials, responsive villagers, and a pass gate to ski straight back up the mountain. | — |

The four guardians wait beyond a threshold: Starfrost Vault, Wind-Eye Chapel, Chain Crucible and Crownless Sanctum. Passing the entrance is safe. Step inside to commit to the duel; victory opens the way back.

**Soundtrack:** [Before the First Run](game/assets/sounds/music/main_menu.ogg) opens on fingerpicked nylon strings and piano. Each act has a quiet exploration cue; each guardian has a distinct score that changes arrangement mid-phrase when the fight reaches its second phase.

| Trail | Exploration music |
| --- | --- |
| Snow Entrance | [First Tracks](game/assets/sounds/music/snow_entrance.ogg): four soft notes rise and settle over warm chords. The exposed trail has a light breeze; the snow shed stays sheltered. |
| Glacier Maze | [Sounding Ice](game/assets/sounds/music/glacier_maze.ogg): a low vibraphone calls over a sparse harp; a soft flute finishes each phrase. The music recedes beneath the skis on sustained glides. |
| Blizzard Highlands | [Lee of the Ridge](game/assets/sounds/music/blizzard.ogg): a long ridge call gets two shorter answering notes; sustained glides bring the wind forward. |
| Ice Cave | [Under the Lamp](game/assets/sounds/music/ice_cave.ogg): a low semitone question drops into a softer echo across the cavern. There is no percussion to compete with the machinery. |
| Snowy Peak | [Last Ascent](game/assets/sounds/music/snowy_peak.ogg): distant horn phrases leave breaks for the wind. At the midpoint the cello recalls the title melody; the score sits further back while skiing. |

| Guardian | Duel | Phase II |
| --- | --- | --- |
| Lan Zhao | [Beneath the Ice](game/assets/sounds/music/starfrost.ogg): viola leans a semitone above the bass; clipped plucks fall silent before the lunge | [Closing Distance](game/assets/sounds/music/starfrost_rise.ogg): tremolo strings and low toms close in without speeding up |
| Herzen | [Break the White Lock](game/assets/sounds/music/keepers.ogg): the original twin-guitar rocker | [Shieldbreak](game/assets/sounds/music/keepers_rise.ogg): a harmonized guitar answers over double kicks |
| Orma | [Diehammer](game/assets/sounds/music/diehammer.ogg): five beats to lift and drop the hammer | [The second stroke](game/assets/sounds/music/diehammer_rise.ogg): muted guitar and metal accents cross the beat |
| Snow King | [The Weight of the Crown](game/assets/sounds/music/crownless.ogg): a low D under organ, cello and timpani | [White Reign](game/assets/sounds/music/crownless_rise.ogg): the same slow tread beneath distorted guitars, choir and running strings |

The soundtrack is original. The unmetered beds in Acts I, III and IV use additive synthesis; the instrumental pieces use S. Christian Collins' [GeneralUser GS](https://www.schristiancollins.com/generaluser.php).

### Layers Beneath and Across the Mountain

- **Behind the Trail (`RescuePassage` & `BackMountain`):** Beside each region's rescue bell sits a recessed mountain arch. Press **F** on the ground to step inside—every act hides a two-layer interior circuit with its own mechanism (sorting racks, thawing pipes, storm sails, acoustic shaft, watchtower telescope), a one-way latch shortcut, a witness letter, and a deeper back-mountain keepsake.
- **Mountain Wells (`MountainWell`):** Catch an updraft through the windmill beams, ride a hoist behind the frozen falls, or double back across the moonlit arcade. Each climb reconnects with a higher trail and hides a refit part.
- **Compass runs (`FlagRun`):** Look for the red pennant at the highland lake and on the summit approach. A blue flag marks the last safe landing. Paired flags call for a second jump. Miss a gap and you return to the flag without losing health or moving your save point.
- **Across the Divide (`PackTraverse` & `NorthTraverse`):** Press **F** at the chevron on the Mail Viaduct to reach the pack road. The lower route links the five acts through stations you open from home. Up on the broken bridges, a blue pennant marks the shelf that catches a missed jump.
- **Twin Peaks:** The two survey plates fit the same arch. Return the sun and moon in either order to link the high roads directly after the second lock. Look through the raised grille to see the familiar peaks from the other side.

![The knight at the broken pack-road viaduct beside a snow-dusted survey chest](docs/blog/images/divide-viaduct.webp)

<a id="maps"></a>
## Progressive Survey Maps & Elevation Atlas

You earn map ink by actually skiing the terrain (`96×72` world cells persisted per save); room entry handles checkpoints, while collision edges ink onto your chart interval by interval as you explore.

- **Hold-to-Peek Pocket Map (`Hold Tab` / `Hold R3`):** Unfolds a dark topographic survey sheet in the upper right without pausing gameplay—showing inked snow runs with slope relief hatching, your coral chevron, a fading ski trail, nearby enemies, and trail glyphs. Release to clear the screen.
- **Side-Elevation Mountain Atlas (`M` / `Back`):** Select a visited room to trace a route through open passes. Double-click a room or zoom in to see the slopes you actually surveyed. Double-click the terrain or zoom out to return to the overview. When new paths appear, use `Enter` or controller `A` to switch between the overview, unexplored branches and skill passages. Cycle through exits with the arrow keys. Click the gold marker or press zoom once to see where to leave the snow. The Pathfinding Bell sketches one room beyond the trail without naming it or revealing its contents.

![Glacier Maze side-elevation survey chart showing hand-cut relief nodes and a gold route leading to the Starfrost Vault](docs/blog/images/region-map.webp)

*In-engine Glacier Maze elevation chart with discovery expanded for demonstration and an active gold route drawn from the East Cirque bivouac to the Starfrost Vault (`星霜冰窟`).*

<a id="screenshots"></a>
## Screenshots

| Dawn Cabin | Mail Viaduct |
| :---: | :---: |
| ![The knight standing inside the dawn cabin with skis, lantern, and frosted mountain window](docs/blog/images/intro-cabin.webp) | ![The knight standing on the painted stone-and-timber Mail Viaduct above the valley](docs/blog/images/mail-viaduct.webp) |
| A quiet departure room looking out onto the pass. | Masonry piers, timber trestles, and hoist headframe. |

| Glacier Melt Camp | Glacier Weighhouse |
| :---: | :---: |
| ![Melt camp with travelling merchant sled, roaring brass brazier, and glacial gorge vista](docs/blog/images/glacier-camp.webp) | ![Lowered weighbridge deck with painted wooden scale house, brass dial, and gear winch](docs/blog/images/glacier-weighhouse.webp) |
| Travelling merchant, lit copper brazier, and glacier vista. | Lower the twin leaves for a 12-second return run. |

| East Cirque · Pocket Map | Highland Survey Lake & Well |
| :---: | :---: |
| ![The knight at the painted red East Cirque expedition tent with the dark pocket map open](docs/blog/images/cirque-pocket-map.webp) | ![Frozen Survey Lake with painted stone hoist hut, snow rod, windmill well mouth, and timber trestles](docs/blog/images/survey-lake.webp) |
| Hold `Tab` to glance at inked slopes; release to stow. | Cracked lake ice, hoist hut, and a windmill well entrance. |

| Ice Cave · Blue Lantern | Post-Boss Summit Descent |
| :---: | :---: |
| ![The knight at the Ice Cave blue-lantern entrance beside a rest bench, iron supply chest, and carved cairn](docs/blog/images/ice-cave.webp) | ![The knight carving downhill at alpenglow past shimmering updraft ribbons beneath the summit flag walk](docs/blog/images/summit-descent.webp) |
| Darkness narrows sight; braking widens the lantern pool. | Shimmering updrafts and more mountain past the final duel. |

| Equipment Refit Workshop | |
| :---: | :--- |
| ![Equipment refit screen showing Snowboard, Helmet, Goggles, and Suit with diamond refit ranks](docs/blog/images/refit-bench.webp) | Spend **eight hidden alpine parts** found in caches and mountain wells at any rest bench to upgrade gear already on your back up to Rank 2—paired with **nine Snow Oath emblems** tuned for control, melee, or exploration. |

<details>
<summary><strong>Character Action Reference Artwork</strong></summary>

![The heroine's standing, skiing, braking, jumping, and combat poses](docs/blog/images/heroine-actions.png)

*Action reference artwork (not a gameplay screenshot). The runtime rider uses a 60-frame registered sprite sheet paired with procedural twin skis (`TwinSkis.gd`), blade-tip slash ribbons, and an unlockable dawn-blonde appearance.*

</details>

<a id="run"></a>
## Run

**Requires Godot 4.6 or newer.**

1. Clone or download this repository:
   ```bash
   git clone https://github.com/Phyll1s0/SKI-KNIGHT.git
   cd SKI-KNIGHT
   ```
2. Open `game/project.godot` in the Godot editor and let the assets import:
   ```bash
   godot --editor --path game
   ```
3. Press **F5** to start from the main menu. After the initial import, you can launch directly from the terminal:
   ```bash
   godot --path game
   ```

<a id="controls"></a>
## Controls

Prompts switch automatically between keyboard and controller input. All primary bindings can be remapped in **Settings → Keybind Settings**, and analog stick deadzone can be tuned in **Gamepad Settings**.

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Move | `A` / `D` *(or `←` / `→`)* | Left Stick / D-Pad |
| Jump / Double Jump | `Space` *(or `W` / `↑`)* | `A` |
| Brake / Carving Dash (hold a direction) | `S` *(or `↓`)* | `L3` *(Left Stick Press)* |
| Edge Spring | Hold `S` to a stop at speed, then `A` or `D` + `Space` | Hold `L3` to a stop, then direction + `A` |
| Melee Attack | `J` | `X` |
| Ice Blade Skill | `K` | `Y` |
| Interact / Enter Passage | `F` | `B` |
| Glance at Pocket Map | Hold `Tab` | Hold `R3` *(Right Stick Press)* |
| Regional Elevation Atlas | `M` | `Back` / `View` |
| Pan / Inspect Atlas | Drag / Hover / Arrow keys | D-Pad / Left Stick |
| Cycle atlas filters | `Enter` | `A` |
| Story Log / turn pages | `N`, then `←` / `→` | D-Pad Up, then Left / Right |
| Inspect Snow Oaths / gear | `I`, then `A` / `D` or `←` / `→` | D-Pad Down, then Left / Right |
| Zoom Map | `=` / `-` *(or scroll)* | `LB` / `RB` |
| Pause / Travel Journal / Cancel | `Esc` | `Start` / `Menu` |

<a id="architecture"></a>
## Architecture & Verification

<details>
<summary><strong>Project Layout, Automated Audits, WebGL Previews, and Asset Pipeline</strong></summary>

```text
game/
├── autoload/         # 12 singletons: GameManager (including charted_tracks),
│                     # EquipmentManager, SkillManager, SnowOathManager,
│                     # StoryLogManager, SaveSystem, SceneManager, InteractionFocus,
│                     # KeybindManager, SoundManager, NotificationManager, PlaytestTelemetry
├── scenes/
│   ├── maps/         # 9 standalone maps + 5 embedded sub-regions (Weighhouse, EastCirque,
│   │                 # SurveyLake, UnderIceWorks, ChainFoundry)
│   ├── player/       # Player.tscn, IceBlade.tscn
│   ├── enemies/      # 19 ordinary enemies, 5 regional elites, 4 lockkeepers
│   ├── systems/      # Interactables, CableCar, WindColumn, RescueDoor, Portals, Shops
│   └── ui/           # MainMenu, HUD, Minimap, FullMap, RestMenu, SnowOathMenu, StoryLog, ...
├── scripts/
│   ├── effects/      # Shaders (SnowLip, ShelfRind, SnowContact, SnowUpdraft, ColdGlass,
│   │                 # SpurMist, CaveShoulders) + HitEffect, SteelContact, SnowAmbient
│   ├── player/       # Player, TwinSkis, RiderImpact, IceBlade
│   ├── enemies/      # Regional patrols, elite duels, and lockkeepers
│   ├── systems/      # MountainVista, AlpineExposure, AlpineStructures, TrailHardware,
│   │                 # TrailProp, TrailEdges, Firn, SnowContact, RescuePassage, MountainWell, ...
│   └── ui/           # MountainChart, TerrainSurvey, TrailChartInk, MapMarkerLayout, RefitBench, ...
├── tests/            # 43 audit scenes + visual snapshot scenes
└── tools/            # verify_campaign.py, preview_web.cjs, build_audio_assets.py,
                      # build_generated_atlases.py, pack_alpine_cast.py
```

### Automated Campaign Verification & WebGL Previews

From the repository root, run the clean-room QA runner (copies only Git-tracked files into a temporary directory, performs a fresh Godot asset import, and runs every audit against a disposable save profile):

```bash
python3 game/tools/verify_campaign.py                   # Full 49-audit suite
python3 game/tools/verify_campaign.py --suite flow      # Saves, gates, stations, training and full journeys
python3 game/tools/verify_campaign.py --suite animation # Movement, impacts, enemies, and audio
```

The flow suite checks the camp loadout, journal, surveyed exits and five complete, input-only trips from a new slot to the village. The gamepad run takes the high descent and skates clear of the foundry rush. The keyboard route uses the double jump earned in the previous act to cross over the same shoulder. Both check that the crown changes sides and finishes its charge. One keyboard run takes the valley and tests a loss and rematch in each keeper chamber. A second crosses the patrol gallery, fights both early sentinels, and returns via the watchtower ridge and buried river. A third explores the east shore and foundry vault, rides the hoist both ways, and rings the village bell with both keepsakes. A fourth recovers from a missed landing, resumes at camp from the main menu, and carries both compasses over the moon gallery to the last keeper. The wind check compares the same ski line at 30, 60 and 120 render frames per second. The cabin run takes the letter on approach, uses one edge spring to clear the roof vent, and completes the slalom on keyboard, D-pad and a partially tilted analog stick at 60 fps and at a deliberately slow 8 fps. Each flag checks speed as the boots reach the post, and a partial forward lean preserves the momentum carried off the lip.

The animation suite checks all 19 patrol species and five elites in their own terrain. It samples visible poses in combat, checks interrupted strides and slope turns, and compares the height of each elite to the tallest local patrol.

Stage any newly added runtime assets before running `verify_campaign.py`, since the runner intentionally excludes untracked files so missing assets can never be masked by a local cache.

To verify isolated headless WebGL release exports (`playwright-core` + Chrome required; never mutates the worktree):

```bash
node game/tools/preview_web.cjs /tmp/ski-preview TestMap GlacierMaze
```

### Asset & Telemetry Notes

- `game/tools/build_audio_assets.py` synthesizes **14 procedural WAV assets**: environment and interaction loops/SFX (`ski_friction_loop`, `brake_snow`, `landing_snow`, `mountain_wind_loop`, `ice_crack`, `narrative_chime`, `cave_ambience_loop`) plus a dedicated combat foley palette (`enemy_swish`, `enemy_rush`, `enemy_heavy`, `enemy_frost`, `listening_bell`, `player_hurt`, `boss_telegraph`).
- `game/tools/pack_alpine_cast.py` and `game/tools/build_generated_atlases.py` register character timelines, boot-pivot alignments, terrain surfaces, foreground props, and VFX atlases.
- Local playtest telemetry (`PlaytestTelemetry`) can export 30-minute run reports (deaths, room stalls, purchases, levels, and boss splits) as JSON/CSV under `user://playtests`.
- Runtime assets and Godot `.import` sidecars are tracked with the project; `.godot/` caches, exported builds, and private design notes are ignored via `.gitignore`.

</details>

---

## Read More

For a deeper look at the skiing feel, mountain architecture, survey maps, and ideas behind the game:

**[Read the SKI KNIGHT dev journal on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
