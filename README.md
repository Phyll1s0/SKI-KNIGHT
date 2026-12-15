<div align="center">

# SKI KNIGHT

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure, built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/Campaign-5%20Acts%20%C2%B7%205%20Circuits%20%C2%B7%20Epilogue-3A7CA5" alt="Five acts, five mountain circuits, and village epilogue">
  <img src="https://img.shields.io/badge/QA-53%20Headless%20Audits-D7A23B" alt="53 automated Godot campaign audit runs">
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

On the lip of the glacier cliff, a red-and-cream survey balloon holds warm air above a weather station you cannot ski up to directly. Far below it, five old patrol circuits still thread the cedar post road, the ice aqueduct, the wind abbey, the chime fault, and the lunar observatory back onto the main mountain—and five glass camera plates wait along the side routes for someone to carry them down to the foothill village.

**SKI KNIGHT** (`滑雪骑士`) follows a young knight stepping out of a dawn cabin to find out why her mentor's medicine sled stopped short of the first lock. Across five painted acts, five connected mountain circuits, and a playable descent into the village below, the same slope can be a runway, a shortcut home, or the run-up to a sword strike.

> **First run:** Open [`game/project.godot`](game/project.godot) in **Godot 4.6+** and press **F5**. The playable build has a Simplified Chinese interface and supports keyboard, mouse, and Xbox-style controllers across **five save slots**. [Setup instructions below.](#run)

![The knight carving across the sunlit Snow Entrance ridge on twin skis with the brass-and-ink trail gauge](docs/blog/images/snow-entrance.webp)

<a id="gameplay"></a>
## Gameplay

- **Carry speed into a stop.** Snowflow boosts melee strikes at 60% and 85% of top speed. Brake on the ground at either tier and a short gold line appears beneath the momentum gauge: swing within **0.78 seconds** (extendable in Trail Options) to spend that speed on one boosted attack, or brake until the skis catch and press a direction with Jump for an **edge spring**—trading the stored strike for horizontal reach rather than height. Aerial swings, partial-stick takeoff momentum, and sustained uphill striding keep speed usable across every kind of terrain.
- **Unlock four alpine techniques.** Progress through the locks and side routes to earn **Parallel Skiing** (higher top speed, instant snow braking, steeper climbs), **Ice Blade** (ranged frost slash, upgraded to dual diagonal blades with Lv.2 Goggles), **Back Flip** (double jump for high archives and flag runs), and **Carving** (all-surface braking and a momentum-preserving carving dash).
- **Read the lockkeepers' footwork, not a HUD.** Four multi-phase lockkeepers guard dedicated chambers beyond the mountain's passes and late ridge trials—**Starfrost Vault**, **Wind-Eye Chapel**, **Chain Crucible**, and **Crownless Sanctum**. There is no keeper health bar and no floating arrow guide: read planted turns, frost gathers, solid body contact, and steel-clash timing directly off the chamber floor. The knight's 14-frame swing keeps blade ribbon and hitbox on one clock, and a loss returns you straight outside the chamber door without moving camp.
- **Learn the mountain's patrols.** The five acts field **3 / 4 / 5 / 5 / 4** regular enemy species—19 in all—plus **five persistent regional elites** (including the three Summit Workshop guardians) and an optional forge duel against the **Bronze Cantor** inside the Ice Cave's Bronze Choir. Only two regular species cross into a neighboring act. Brake against a Kite Herald's downdraft, silence Listening Bells with a pair of tuning forks, interrupt a Gale Falcon mid-dive, or follow a Mirror Skater's cut in the snow rather than her silhouette.
- **Stitch the Cold Suit, refit gear, and clasp your Snow Oaths.** Gather three fabric samples (`风雪针样`) from across the mountain so the outfitter can tailor your Cold Suit; bring eight hidden alpine parts to the ski artisan to refit **Skis**, **Helmet**, **Goggles**, and **Suit** up to Rank 2; claim three permanent fittings from the Summit Workshops; and slot **9 Snow Oaths** (`雪誓徽记`) across **Control**, **Melee**, and **Exploration** rows into a 3–6 slot clasp. Press `I` to inspect worn gear and learned techniques.
- **Pack light.** `B` opens your backpack with the coins, loose materials, and objects you still carry. Fitted parts leave the pack, but their stories stay in the journal. Only the village smith and the workshop in the Act III forecourt can fit parts. The glacier outfitter can stitch a coat before the high winds.
- **Travel by illustrated folio and five save slots.** The pause journal (`山行手记`), camp outfitters, and trail options share a leather-bound field book. Opening a camp automatically heals, refreshes Oaths, and writes to the active slot; lockkeeper victories save before the story continues, raising the level cap from 3 to 5, 7, and 10 with excess experience carried over.
- **Develop five glass plates.** Trail letters, steles, lockkeeper archives, and **five photographic glass plates** gather inside the bookmarked **Story Log** (`N`). Collecting all five plates and returning home develops a sixth negative and **reopens the foothill village under the aurora**, where ringing the village bell answers the mountain's signal wire.

![The knight facing Ice Lynx Lan Zhao inside the painted Starfrost Vault without a boss HUD](docs/blog/images/star-vault-lynx.webp)

<sub>The first lockkeeper, <strong>Ice Lynx &middot; Lan Zhao</strong>, inside the painted Starfrost Vault (<code>星霜冰窟</code>): low rushes sweep the floor, arcing pounces threaten only on descent, and every cue comes from posture and snow spray rather than HUD bars or arrow guides.</sub>

<a id="the-mountain"></a>
## The Mountain

Continuous overscanned mountain panoramas, painted stone-and-timber architecture, slope-seated snowbank contacts, and world-anchored firn edges unite a dawn cabin, five calligraphy-titled acts, five embedded sub-regions, two cross-divide corridors, five connected mountain circuits, and a playable village epilogue:

| Act & Region | Landmarks & Route Structure | Lockkeeper |
| --- | --- | --- |
| **Prologue · Dawn Cabin** | Leave the cabin, cross the smith’s courtyard, and pass under the timber arch onto the training slope. The home door opens both ways. | — |
| **Act I · Snow Entrance** (`雪山入口`) | Wind pennants, bell and **Snow Shed** roof jump, cedar valley, wind-bell shelter, lift gorge, mentor observatory, masonry **Mail Viaduct**, and the eight-room **Lost Post Road** (`LastPost`). | — |
| **Act II · Glacier Maze** (`冰川迷宫`) | Melt camp & travelling outfitter, three low-friction ice tongues, lowerable **Glacier Weighbridge**, arched first-lock porch, two-level **East Cirque** border pass, and the **Survey Balloon** ascending to the cloud station and **Haul Gallery**. | **Ice Lynx · Lan Zhao** *(`星霜冰窟` · First Lock)* |
| **Act III · Blizzard Highlands** (`暴风雪高地`) | Cycling crosswinds, calibrated wind vane, sheltered watchtower workshop, updraft rifts, frozen **Survey Lake** loop, **Spillway Sails**, and the **Wind-Return Flag Run** (`回风旗谷`) guarding the chapel approach. | **Frozen Guard · Herzen** *(`风眼礼堂` · Second Lock)* |
| **Act IV · Ice Cave** (`地下冰窟`) | Darkness veil widened by braking or Lv.2 Goggles, blue entrance lantern, buried river, hoist in the **Under-Ice Works**, **Chain Foundry** freight bucket, and the **Bronze Choir** (`CastingCanal` → `Counterpoise` → `BellCourt`, home of the optional **Bronze Cantor**). | **Avalanche Giant · Orma** *(`铸锁炉心` · Third Lock)* |
| **Act V · Snowy Peak** (`雪山顶峰`) | Alpenglow ridge, jetstream gusts, **Star-Hung Flag Ridge** (`悬星旗脊`), broken-crown sanctum, and the post-boss **New Snow Descent** with updraft ribbons and high flag-walk back toward the valley. | **Snow King** *(`无冠圣堂` · The Last Gate)* |
| **Epilogue · Village** (`山脚村庄`) | Signal wire holding five station return lamps, collection memorials, responsive villagers, supper at the cabin, and the road back to Snow Entrance. Bring home all five glass plates for an **aurora** visible even through the cabin windows. | — |

### Five Connected Circuits & Deeper Layers

- **Five Mountain Circuits (`ForestPost`, `RimeWorks`, `WindAbbey`, `ChimeFault`, `MoonTraverse`):** Each act connects seamlessly to an outlying circuit—the **Cedar Post Road**, **Glacier Aqueduct**, **Windwheel Abbey**, **Under-Shaft Chime Fault**, and **Crescent Moon Traverse**—looping back onto the mountain with its own backdrop, timber architecture, patrols, and photographic glass plate.
- **Behind the Trail (`RescuePassage` & `BackMountain`):** Beside each region's rescue bell sits a recessed mountain arch. Press **F** on the ground to step inside—every act hides an interior circuit with its own mechanism (sorting racks, thawing pipes, storm sails, acoustic shaft, watchtower telescope), a one-way latch shortcut, a witness letter, and a deeper back-mountain keepsake.
- **Mountain Wells & Summit Workshops (`MountainWell` & `SummitWorkshop`):** Catch an updraft through the windmill beams, ride a hoist behind the frozen falls, or cross the moonlit arcade to reach three hidden workshops guarded by persistent elites—each awarding a refit part and a permanent fitting (`帆骨尾翼`, `水轮悬衬`, or `校星镜片`).
- **Late Compass Flag Runs (`FlagRun`):** Red and blue pennants mark two aerial courses guarding the late lockkeepers (`回风旗谷` and `悬星旗脊`). Miss a gap and you return to the last blue flag without losing health or moving camp; clearing each run earns a permanent compass (`领滑员的罗盘` / `归途罗盘`) and unlocks a surface return bypass.
- **Across the Divide (`PackTraverse` & `NorthTraverse`):** Press **F** at the chevron on the Mail Viaduct to reach the pack road linking the five acts through home-opened stations, and return the twin sun and moon survey plates to join the high roads directly after the second lock.

![The red-and-cream Survey Balloon waiting on the glacier cliff edge above the mist](docs/blog/images/glacier-balloon.webp)

<sub>The <strong>Survey Balloon</strong> at <code>探空台</code> lifts the knight into the cloud weather station above Glacier Maze, opening the aerial Haul Gallery and one of the mountain's five glass plates.</sub>

### Soundtrack

The soundtrack consists of **14 original Vorbis tracks**—[Before the First Run](game/assets/sounds/music/main_menu.ogg) opens the title screen on fingerpicked nylon strings and piano, five quiet trail scores pull back dynamically when skis cut across snow, and four lockkeeper scores crossfade mid-phrase into their Phase-II arrangements.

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
| Orma | [Diehammer](game/assets/sounds/music/diehammer.ogg): five beats to lift and drop the hammer | [The Second Stroke](game/assets/sounds/music/diehammer_rise.ogg): muted guitar and metal accents cross the beat |
| Snow King | [The Weight of the Crown](game/assets/sounds/music/crownless.ogg): a low D under organ, cello and timpani | [White Reign](game/assets/sounds/music/crownless_rise.ogg): the same slow tread beneath distorted guitars, choir and running strings |

The unmetered beds in Acts I, III, and IV use additive synthesis (`trail_atmospheres.py`); the instrumental pieces use S. Christian Collins' [GeneralUser GS](https://www.schristiancollins.com/generaluser.php) via FluidSynth (`render_score.py` and `render_feature_music.py`).

<a id="maps"></a>
## Progressive Survey Maps & Elevation Atlas

You earn map ink only by physically skiing the terrain (`96×72` world cells persisted per save; reuniting early rescue letters widens your charting brush while wearing Goggles). **Visited-only sketching (`ChartPlaces`)** stamps camps, outfitters, cave mouths, and lockkeeper chambers only once you have seen them—removing room item checklists and enemy radar so the map reads like a real mountain survey.

- **Hold-to-Peek Pocket Map (`Hold Tab` / `Hold R3`):** Unfolds a dark topographic survey sheet in the upper right without pausing gameplay—showing inked snowlines, your rider marker, a fading ski trail, and visited camp or door marks. Release to clear the screen.
- **Side-Elevation Mountain Atlas (`M` / `Back`):** Switch between the silver-ink regional route overview (`全山`) and zoomed terrain snowlines (`雪道`), filter by all routes / unexplored exits / skill passages (`Enter` or controller `A`), and **click any paired cave mouth** to unfold a live inset of its destination snowline before you cross. The Pathfinding Bell sketches one room beyond the trail without naming it or revealing its contents.

![Glacier Maze side-elevation mountain chart drawn in silver ink over nocturnal peaks](docs/blog/images/region-map.webp)

*In-engine Glacier Maze chart with regional discovery expanded for demonstration, linking the Melt Camp, Weighbridge, East Cirque, Survey Balloon station, and Starfrost Vault (`星霜冰窟`).*

<a id="screenshots"></a>
## Screenshots

| Dawn Cabin | Moon Traverse Circuit |
| :---: | :---: |
| ![The knight standing inside the dawn cabin with skis, lantern, and frosted mountain window](docs/blog/images/intro-cabin.webp) | ![The knight carving through the Moon Traverse circuit under a crescent moon and aurora](docs/blog/images/moon-traverse.webp) |
| A quiet departure room looking out onto the pass. | One of five connected mountain circuits under the aurora. |

| Wind-Eye Chapel · Herzen | Chain Crucible · Orma |
| :---: | :---: |
| ![The knight facing Frozen Guard Herzen inside the vaulted stone Wind-Eye Chapel](docs/blog/images/wind-chapel-guard.webp) | ![The knight facing Avalanche Giant Orma beneath the giant chain drum in the Chain Crucible](docs/blog/images/chain-crucible-giant.webp) |
| Vaulted mountain chapel with chamber door and shield-riposte duel. | Subterranean chain drum, iron ice floor, and sweeping tether strikes. |

| Crownless Sanctum · Snow King | East Cirque · Pocket Map |
| :---: | :---: |
| ![The knight facing the Snow King in the Crownless Sanctum above an astrolabe ice floor](docs/blog/images/crown-sanctum-king.webp) | ![The knight at the painted East Cirque expedition tent with the dark pocket map open](docs/blog/images/cirque-pocket-map.webp) |
| Broken hanging crown and engraved astrolabe beneath the summit ice. | Hold `Tab` to glance at inked slopes and visited marks; release to stow. |

| Illustrated Field Folio (`山行手记`) | Outfitter Ledger & Cold-Suit Pattern |
| :---: | :---: |
| ![Two-page leather-bound Field Folio displaying the current vista, objective, stats, and gear](docs/blog/images/journey-folio.webp) | ![Two-page Outfitter Ledger displaying the travelling merchant, three Cold Suit fabrics, and shop offers](docs/blog/images/outfitter-ledger.webp) |
| Two-page travel journal bound with your current vista and kit. | Gather three mountain fabrics (`风雪针样`) to tailor the Cold Suit. |

| Snow Oath Brooch Matrix & Clasp | Story Log & Developed Glass Plate |
| :---: | :---: |
| ![Snow Oath menu showing nine gilded brooches in three discipline rows and the top slot clasp](docs/blog/images/snow-oath-clasp.webp) | ![Bookmarked Story Log parchment page displaying the developed sixth Glass Plate of the aurora village](docs/blog/images/story-log-plate.webp) |
| Nine emblems across Control, Melee, and Exploration in a 3–6 slot clasp. | Bookmarked parchment entries that develop your photographic glass plates. |

<details>
<summary><strong>Character Action Reference Artwork</strong></summary>

![The heroine's standing, skiing, braking, jumping, and combat poses](docs/blog/images/heroine-actions.png)

*Action reference artwork (not a gameplay screenshot). The runtime rider uses an optical-flow 60-frame motion atlas (`alpine_rider_motion.webp`) paired with slope-feeling procedural twin skis (`TwinSkis.gd`), blade-tip slash ribbons, and an unlockable dawn-blonde appearance.*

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

Prompts switch automatically between keyboard and controller input. All primary bindings can be remapped in **Settings → Keybind Settings**, analog stick deadzone can be tuned in **Gamepad Settings**, and comfort options (`steady_brake`, `long_edge`, audio mix, snow/title toggles) live in **Options**.

| Action | Keyboard Default | Gamepad Default |
| --- | --- | --- |
| Move | `A` / `D` *(or `←` / `→`)* | Left Stick / D-Pad |
| Jump / Double Jump | `Space` *(or `W` / `↑`)* | `A` |
| Brake / Carving Dash (hold a direction) | `S` *(or `↓`)* | `L3` *(Left Stick Press)* |
| Edge Spring | Hold `S` to a stop at speed, then `A` or `D` + `Space` | Hold `L3` to a stop, then direction + `A` |
| Melee Attack (ground or aerial) | `J` | `X` |
| Ice Blade Skill | `K` | `Y` |
| Interact / Enter Passage / Board Balloon | `F` | `B` |
| Glance at Pocket Map | Hold `Tab` | Hold `R3` *(Right Stick Press)* |
| Regional Elevation Atlas | `M` | `Back` / `View` |
| Pan / Inspect Atlas / Follow Cave Mouth | Drag / Click / Arrow keys | D-Pad / Left Stick |
| Cycle Atlas Filters | `Enter` | `A` |
| Story Log / Turn Pages | `N`, then `←` / `→` | D-Pad Up, then Left / Right |
| Backpack | `B` or Pause → Backpack | Pause → Backpack, or the first rest tile |
| Inspect Field Kit (Oaths, Gear & Techniques) | `I`, then `A` / `D` or `←` / `→` | D-Pad Down, then Left / Right |
| Zoom Map | `=` / `-` *(or scroll)* | `LB` / `RB` |
| Pause / Travel Folio / Cancel | `Esc` | `Start` / `Menu` |

<a id="architecture"></a>
## Architecture & Verification

<details>
<summary><strong>Project Layout, Automated Audits, WebGL Previews, and Asset Pipeline</strong></summary>

```text
game/
├── autoload/         # 13 singletons: GameManager (charted_tracks & sighted_places),
│                     # EquipmentManager, SkillManager, SnowOathManager, StoryLogManager,
│                     # SaveSystem (5 slots), SceneManager, InteractionFocus,
│                     # KeybindManager, SoundManager, NotificationManager,
│                     # TrailOptions, PlaytestTelemetry
├── scenes/
│   ├── maps/         # 19 maps: IntroCabin, 5 main acts, EndingVillage, 5 embedded
│   │                 # sub-regions (Weighhouse, EastCirque, SurveyLake, UnderIceWorks,
│   │                 # ChainFoundry), 2 divides (PackTraverse, NorthTraverse), and
│   │                 # 5 mountain circuits (ForestPost, RimeWorks, WindAbbey,
│   │                 # ChimeFault, MoonTraverse)
│   ├── player/       # Player.tscn, IceBlade.tscn
│   ├── enemies/      # 19 regular patrol species, 5 regional elites, 4 lockkeepers
│   │                 # (+ scripted BronzeCantor optional forge boss)
│   ├── systems/      # Interactables, CableCar, WindColumn, RescueDoor, Portals, Shops
│   └── ui/           # MainMenu, HUD, Minimap, FullMap, RestMenu, SnowOathMenu, StoryLog, ...
├── scripts/
│   ├── effects/      # Shaders (SnowLip, ShelfRind, SnowContact, SnowUpdraft, ColdGlass,
│   │                 # SpurMist, CaveShoulders, AlbumWash) + HitEffect, SteelContact
│   ├── player/       # Player, TwinSkis, RiderImpact, IceBlade
│   ├── enemies/      # Regional patrols, elites, BronzeCantor, and lockkeepers
│   ├── patrol/       # Five mountain circuit builders (PineBook, RimeBook, AbbeyBook,
│   │                 # FaultBook, LuneBook, PassBook, PatrolLinks, MountainWorks)
│   ├── systems/      # MountainVista, AlpineExposure, TrailHardware, SurveyBalloon,
│   │                 # HaulGallery, LastPost, SpillwaySails, CastingCanal, Counterpoise,
│   │                 # BellCourt, GlassPlate, KeeperChamber, FlagRun, SummitWorkshop, ...
│   └── ui/           # FieldFolio, RidgeLedger, JourneyLeaf, OutfitterLeaf, TrailGauge,
│                     # ChartPlaces, ProfileInk, MountainChart, TerrainSurvey, RefitBench, ...
├── tests/            # 44 *Audit.tscn headless scenes (53 runs via verify_campaign.py)
└── tools/            # verify_campaign.py, preview_web.cjs, render_score.py,
                      # render_feature_music.py, trail_atmospheres.py, build_audio_assets.py,
                      # build_generated_atlases.py, pack_alpine_cast.py,
                      # pack_rider_motion.py, pack_vault_lynx.py, pack_patrol_sentry.py
```

### Automated Campaign Verification & WebGL Previews

From the repository root, run the clean-room QA runner (copies only Git-tracked files into a temporary directory, performs a fresh Godot asset import, and runs every audit against a disposable save profile):

```bash
python3 game/tools/verify_campaign.py                   # Full campaign, UI, rendering, and movement audits
python3 game/tools/verify_campaign.py --suite flow      # Saves, gates, folio, circuits, and full journeys
python3 game/tools/verify_campaign.py --suite animation # Movement, impacts, patrols, workshops, and audio
```

The flow suite checks the camp loadout, backpack, artisan refits, illustrated field folio, visited-only charts, paired cave mouths, and end-to-end input-driven journeys from a fresh slot to the village—including the completionist `GrandTourAudit` across the Lost Post Road, Survey Balloon, Haul Gallery, Spillway Sails, Bronze Choir, Bronze Cantor, all five Glass Plates, and the aurora village reopening; multi-route `HomecomingAudit` runs (gamepad, keyboard, and chamber rematches); `PassExtensionAudit` and `RidgeJourneyAudit` across the mountain circuits and Summit Workshops; `CompassJourneyAudit` across both late Flag Runs; `WindPaceAudit` comparing the exact ski line across 30, 60, and 120 fps; and `CourseRunAudit` verifying takeoff momentum and edge springs across keyboard, D-pad, and partial analog stick at 60 fps and 8 fps.

The animation suite checks all 19 patrol species, five regional elites, and the four lockkeepers in their own terrain—sampling visible combat poses, planted turns, interrupted strides, recovery frames, and audio cues.

Stage any newly added runtime assets before running `verify_campaign.py`, since the runner intentionally excludes untracked files so missing assets can never be masked by a local cache.

To verify isolated headless WebGL release exports (`playwright-core` + Chrome required; never mutates the worktree):

```bash
node game/tools/preview_web.cjs /tmp/ski-preview TestMap GlacierMaze
```

### Asset, Audio & Telemetry Notes

- `game/tools/render_score.py`, `render_feature_music.py`, and `trail_atmospheres.py` produce the **14 original `.ogg` music tracks** (title waltz, 5 trail cues, 4 lockkeeper duel scores, and 4 bar-aligned Phase-II arrangements).
- `game/tools/build_audio_assets.py` synthesizes **14 procedural WAV foley/ambient assets** (`ski_friction_loop`, `brake_snow`, `landing_snow`, `mountain_wind_loop`, `ice_crack`, `narrative_chime`, `cave_ambience_loop`, plus `enemy_swish`, `enemy_rush`, `enemy_heavy`, `enemy_frost`, `listening_bell`, `player_hurt`, `boss_telegraph`).
- `game/tools/pack_rider_motion.py`, `pack_vault_lynx.py`, `pack_patrol_sentry.py`, `pack_alpine_cast.py`, and `build_generated_atlases.py` build OpenCV DIS optical-flow motion atlases, boot-pivot registrations, terrain strata, and foreground sheets.
- Local playtest telemetry (`PlaytestTelemetry`) can export 30-minute run reports (deaths, room stalls, purchases, levels, and boss splits) as JSON/CSV under `user://playtests`.
- Runtime assets and Godot `.import` sidecars are tracked with the project; `.godot/` caches, exported builds, and private design notes are ignored via `.gitignore`.

</details>

---

## Read More

For a deeper look at the skiing feel, mountain architecture, survey maps, and ideas behind the game:

**[Read the SKI KNIGHT dev journal on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
