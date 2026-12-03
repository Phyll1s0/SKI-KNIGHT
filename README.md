<div align="center">

# SKI KNIGHT

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure, built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/Campaign-5%20Acts%20%2B%20Epilogue-3A7CA5" alt="Five playable acts and village epilogue">
  <img src="https://img.shields.io/badge/QA-25%20Headless%20Audits-D7A23B" alt="25 automated Godot campaign audits">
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

**SKI KNIGHT** (`滑雪骑士`) follows a young knight stepping out of a dawn cabin to trace the history of four mountain locks. Across five acts—and a playable descent into the village below—the same slope can be a runway, a shortcut home, or the run-up to a sword strike.

> **First run:** Open [`game/project.godot`](game/project.godot) in **Godot 4.6+** and press **F5**. The playable build has a Simplified Chinese interface and supports keyboard, mouse, and Xbox-style controllers. [Setup instructions below.](#run)

![The knight carving across the sunlit Snow Entrance ridge on twin skis](docs/blog/images/snow-entrance.webp)

<a id="gameplay"></a>
## Gameplay

- **Turn momentum into an opening.** Gravity accelerates you downhill across layered snow exposures, banking procedural twin skis into turns and braking sprays. Building speed fills **Snowflow** (`雪流`), amplifying melee strikes at 60% (`1.15x`) and 85% (`1.30x`) of top speed—while strong braking, reversal assistance, coyote time, and buffered jumps/attacks keep tight landings controllable.
- **Unlock four alpine techniques.** Progress through the locks and side routes to earn **Parallel Skiing** (higher speed, snow braking, steeper slopes), **Ice Blade** (ranged frost slash, upgraded to dual diagonal blades with Lv.2 Goggles), **Back Flip** (double jump for high archives and observatories), and **Carving** (all-surface braking and a momentum-preserving carving dash).
- **Read the fight and recover cleanly.** Regular sentries, mortars, ice cats, armored bears, mine machines, and four multi-phase lockkeepers telegraph every attack through windup, active, and recovery beats—with no cheap contact-damage polling. Impacts split into **Graze**, **Light**, and **Heavy**: ice pellets graze without breaking your swing, heavy blows knock you back while still letting you brake during stagger, and a pulsing frost tint gives you room to recover before another hit can land.
- **Refit gear and shape your Snow Oaths.** Upgrade four core pieces—**Snowboard**, **Helmet**, **Goggles**, and **Suit**—at rest benches using eight hidden alpine parts (`Pine Resin Wax`, `Cushioning Felt`, `Clear Lens`, `Silver Lining`). Pair them with **9 Snow Oath emblems** (`雪誓徽记`) across a 3–6 notch capacity spanning **Control**, **Melee**, and **Exploration**.
- **Follow what was left behind.** Read trail letters, steles, and lockkeeper archives in the **Story Log** (`N`), light five mountain stations, and ski past the final duel into a homecoming village whose roof-strung return lamps and villagers remember what you restored.

<a id="the-mountain"></a>
## The Mountain

The campaign runs seamlessly from a dawn cabin through five calligraphy-titled acts, five embedded side sub-regions, two cross-divide corridors, and a playable village epilogue:

| Act & Region | Landmarks & Route Structure | Lockkeeper |
| --- | --- | --- |
| **Prologue · Dawn Cabin** | Warm hearth, loft knot-sketch, and gentle first run straight onto the mountainside. | — |
| **Act I · Snow Entrance** (`雪山入口`) | Training slalom ridge, under-mountain **Snow Shed**, cedar valley, wind-bell shelter, lift gorge, mentor observatory, and high **Mail Viaduct**. | — |
| **Act II · Glacier Maze** (`冰川迷宫`) | Melt camp & travelling merchant, three low-friction ice tongues, lowerable **Glacier Weighbridge** (12-second return trial), and the two-level **East Cirque** border pass. | **Ice Lynx · Lan Zhao** *(First Lock)* |
| **Act III · Blizzard Highlands** (`暴风雪高地`) | Cycling crosswinds, calibrated wind vane, sheltered watchtower workshop, updraft rifts, and the frozen **Survey Lake** trestle & hoist loop. | **Frozen Guard · Herzen** *(Second Lock)* |
| **Act IV · Ice Cave** (`地下冰窟`) | Darkness veil widened by braking or Lv.2 Goggles, blue entrance lantern, **Under-Ice Works** buried river & drum winch, and **Chain Foundry** (`Reel Runner`, `Ice Caliper`, `Boring Bell`, freight bucket). | **Avalanche Giant · Orma** *(Third Lock)* |
| **Act V · Snowy Peak** (`雪山顶峰`) | Alpenglow ridge, jetstream gusts, broken-crown throne, and the post-boss **New Snow Descent** & high flag-walk back toward the valley. | **Snow King** *(The Last Gate)* |
| **Epilogue · Village** (`山脚村庄`) | Signal wire holding five station return lamps, collection memorials, responsive villagers, and a pass gate to ski straight back up the mountain. | — |

### Layers Beneath and Across the Mountain

- **Behind the Trail (`RescuePassage` & `BackMountain`):** Beside each region's rescue bell sits a recessed mountain arch. Press **F** on the ground to step inside—every act hides a two-layer interior circuit with its own mechanism (sorting racks, thawing pipes, storm sails, acoustic shaft, watchtower telescope), a one-way latch shortcut, a witness note, and a deeper back-mountain keepsake.
- **Mountain Wells (`MountainWell`):** In Acts III–V, vertical stone wells topped with windmill vanes, ice prisms, or lunar arches cut through the mountain between outdoor rooms and hold collectible equipment refit parts.
- **Across the Divide (`PackTraverse` & `NorthTraverse`):** At the training ridge's mail viaduct, look for the brass twin-peak signpost and press **F**. Two high-altitude traverse corridors connect all five chapters through unlockable home stations and a boss-gated saddle pass—follow the sheltered pack road without jumping, or climb the broken stone viaduct for a surveyor's note.

![The knight at the broken pack-road viaduct above the lower snow route](docs/blog/images/divide-viaduct.webp)

<a id="maps"></a>
## Live Alpine Survey Maps

Both maps are surveyed directly from the world's walkable terrain geometry rather than hand-drawn boxes:

- **Hold-to-Peek Pocket Map (`Hold Tab` / `Hold R3`):** Unfolds a dark topographic survey sheet in the upper right without pausing gameplay—showing slope relief hatching, your coral chevron, a fading ski trail, nearby enemies, and trail symbols. Release to clear the screen.
- **Regional Survey Atlas (`M` / `Back`):** Opens the full region with surveyed snow lines (`实线 雪道`), dashed cable runs (`· · · 索道`), stacked depth passages (`解冻渠` / `蓝冰背槽`), room filters (`All`, `Unknown Exits`, `Ability Gates`, `Incomplete Challenges`), and non-overlapping marker clustering.

![Glacier Maze regional survey atlas showing live snow slopes, East Cirque, and stacked rescue layers](docs/blog/images/region-map.webp)

*In-engine regional survey atlas with Glacier Maze discovery expanded for demonstration. During normal play, rooms and hidden layers are revealed as you explore.*

<a id="screenshots"></a>
## Screenshots

| Dawn Cabin | East Cirque · Pocket Map |
| :---: | :---: |
| ![The knight standing inside the dawn cabin with skis, lantern, and frosted mountain window](docs/blog/images/intro-cabin.webp) | ![The knight at the East Cirque bivouac with the dark topographic pocket map held open](docs/blog/images/cirque-pocket-map.webp) |
| The journey begins in a quiet cabin looking onto the pass. | Hold `Tab` to glance at the live topo chart; release to stow. |

| Highland Survey Lake & Mountain Well | The Third Lock Arena |
| :---: | :---: |
| ![The knight on frozen Survey Lake beside the rescue hut, snow rod, and windmill well mouth](docs/blog/images/survey-lake.webp) | ![The knight dodging the Avalanche Giant's chained counterweight in the Ice Cave arena](docs/blog/images/third-lock-arena.webp) |
| Frozen lake ice, survey rods, and a windmill well entrance. | Chain-wielding third lockkeeper with the map stowed. |

| Equipment Refit Workshop | Post-Boss Summit Descent |
| :---: | :---: |
| ![Equipment refit screen showing Snowboard, Helmet, Goggles, and Suit with diamond refit ranks](docs/blog/images/refit-bench.webp) | ![The knight carving downhill at alpenglow beneath the summit flag walk](docs/blog/images/summit-descent.webp) |
| Spend eight hidden alpine parts at rest benches to refit gear. | More mountain awaits on the other side of the final fight. |

<details>
<summary><strong>Character Action Reference Artwork</strong></summary>

![The heroine's standing, skiing, braking, jumping, and combat poses](docs/blog/images/heroine-actions.png)

*Action reference artwork (not a gameplay screenshot). The runtime rider uses a 24-frame registered sprite sheet paired with procedural twin skis (`TwinSkis.gd`), alongside layered mountain exposures, regional treelines, and hand-painted waymarks.*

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
| Brake / Carving Dash | `S` *(or `↓`)* | `L3` *(Left Stick Press)* |
| Melee Attack | `J` | `X` |
| Ice Blade Skill | `K` | `Y` |
| Interact / Enter Passage | `F` | `B` |
| Glance at Pocket Map | Hold `Tab` | Hold `R3` *(Right Stick Press)* |
| Regional Survey Map | `M` | `Back` / `View` |
| Story Log | `N` | D-Pad Up |
| Zoom Map | `=` / `-` *(or scroll)* | `LB` / `RB` |
| Pause / Travel Journal / Cancel | `Esc` | `Start` / `Menu` |

<a id="architecture"></a>
## Architecture & Verification

<details>
<summary><strong>Project Layout, Automated Audits, and Asset Pipeline</strong></summary>

```text
game/
├── autoload/         # 12 singletons: GameManager, EquipmentManager, SkillManager,
│                     # SnowOathManager, StoryLogManager, SaveSystem, SceneManager,
│                     # InteractionFocus, KeybindManager, SoundManager, NotificationManager,
│                     # PlaytestTelemetry
├── scenes/
│   ├── maps/         # 9 standalone maps + 5 embedded sub-regions (Weighhouse, EastCirque,
│   │                 # SurveyLake, UnderIceWorks, ChainFoundry)
│   ├── player/       # Player.tscn, IceBlade.tscn
│   ├── enemies/      # Normal foes, 3 mine machines, 4 lockkeepers + ArmoredIceBear
│   ├── systems/      # Interactables, CableCar, WindColumn, RescueDoor, Portals, Shops
│   └── ui/           # MainMenu, HUD, Minimap, FullMap, RestMenu, SnowOathMenu, StoryLog, ...
├── scripts/          # GDScript gameplay, TwinSkis, RiderImpact, AlpineExposure,
│                     # TrailProp, TerrainSurvey, TrailChartInk, MapMarkerLayout, shaders
├── tests/            # 25 headless campaign/combat/route/UI audits + visual snapshot scenes
└── tools/            # verify_campaign.py, build_audio_assets.py,
                      # build_generated_atlases.py, pack_alpine_cast.py
```

### Automated Campaign Verification

From the repository root, run the clean-room QA runner (copies only Git-tracked files into a temporary directory, performs a fresh Godot asset import, and runs every audit against a disposable save profile):

```bash
python3 game/tools/verify_campaign.py                  # Full 25-audit suite
python3 game/tools/verify_campaign.py --suite flow     # Saves, lifecycle, gates, and trail stations
python3 game/tools/verify_campaign.py --suite animation # Movement, impacts, enemies, and audio
```

Stage any newly added runtime assets before running `verify_campaign.py`, since the runner intentionally excludes untracked files so missing assets can never be masked by a local cache.

### Asset & Telemetry Notes

- `game/tools/build_audio_assets.py` synthesizes the 8 procedural WAV sound effects and ambience loops (`ski_friction_loop`, `brake_snow`, `landing_snow`, `mountain_wind_loop`, `ice_crack`, `boss_telegraph`, `narrative_chime`, `cave_ambience_loop`).
- `game/tools/pack_alpine_cast.py` and `game/tools/build_generated_atlases.py` register character timelines, boot-pivot alignments, terrain surfaces, foreground props, and VFX atlases.
- Local playtest telemetry (`PlaytestTelemetry`) can export 30-minute run reports (deaths, room stalls, purchases, levels, and boss splits) as JSON/CSV under `user://playtests`.
- Runtime assets and Godot `.import` sidecars are tracked with the project; `.godot/` caches, exported builds, and private design notes are ignored via `.gitignore`.

</details>

---

## Read More

For a deeper look at the skiing feel, mountain architecture, survey maps, and ideas behind the game:

**[Read the SKI KNIGHT dev journal on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
