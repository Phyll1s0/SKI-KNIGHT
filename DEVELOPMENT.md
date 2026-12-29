# Development and verification

[SKI KNIGHT](README.md) · [Controls](CONTROLS.md) · [Mountain](MOUNTAIN.md) · [Soundtrack](SOUNDTRACK.md)

Use the [local setup](README.md#run) for the first import. Commands below run from the repository root. Open [`game/project.godot`](game/project.godot) in the standard edition of Godot 4.6.2.

## Find the code

- [Project settings](game/project.godot) select the [main menu](game/scenes/ui/MainMenu.tscn). [Autoloads](game/autoload) manage input, saves, travel, the score and the session.
- [Map scenes](game/scenes/maps) define the regions. [Circuit builders](game/scripts/patrol) place the switchbacks and their interactable objects. [Shared systems](game/scripts/systems) include camps, portals, workshops and the chronicle.
- [Player scripts](game/scripts/player) handle skiing and combat. [Enemies](game/scripts/enemies) and [visual effects](game/scripts/effects) share the same scene tree.
- [UI scripts](game/scripts/ui) draw the menus, HUD and maps. [ChartPlaces](game/scripts/ui/ChartPlaces.gd) records sightings and [MountainChart](game/scripts/ui/MountainChart.gd) lays out the regional chart.
- [Test scenes](game/tests) and [project tools](game/tools) live inside the Godot project. [Assets](game/assets) include fonts, sprites, sound and generated atlases.

## Run a campaign check

Use Python 3 and put Godot on `PATH`. Install `uv` or provide `fonttools==4.63.0` in the Python environment for the two font checks. The runner imports a clean copy of Git-tracked files and gives each case its own temporary save profile.

Stage newly added runtime assets before running `verify_campaign.py`, since the runner intentionally excludes untracked files so missing assets cannot be masked by local caches.

Start with the suite closest to your change. Pass `--godot /path/to/godot` to use a specific executable.

```sh
python3 game/tools/verify_campaign.py --suite switchbacks # Landings, turn cues, map layers and keepsakes
python3 game/tools/verify_campaign.py --suite flow      # Saves, gates, folio, pack, refits, circuits, journeys
python3 game/tools/verify_campaign.py --suite animation # Movement, sword impacts, patrols, workshops, audio
python3 game/tools/verify_campaign.py --suite audio     # Audio cues, keeper chambers, retries, score exit
python3 game/tools/verify_campaign.py                   # All scenes and input, route and frame-rate variants
```

<details>
<summary>What the campaign suites exercise</summary>

- **Switchbacks and the village album.** [PrintSlopeAudit](game/tests/PrintSlopeAudit.gd) skis the five routes with two sets of gear. [OutcropAudit](game/tests/OutcropAudit.gd) checks the rock below the snow. [AfterlightAudit](game/tests/AfterlightAudit.gd) exercises both interaction orders with keyboard and simulated controller input. [AfterlightAlbumAudit](game/tests/AfterlightAlbumAudit.gd) checks all 1,024 combinations of plates and keepsakes. It also checks that closing the album after a controller remap leaves the rider at rest.
- **Returning by a different route.** [PrintCircuitAudit](game/tests/PrintCircuitAudit.gd) enters through the actual doors and skis back out. [IceReadAudit](game/tests/IceReadAudit.gd) and [MoonFanAudit](game/tests/MoonFanAudit.gd) cover the glacial crossings and summit landings. [PrintMapAudit](game/tests/PrintMapAudit.gd) checks that unexplored layers stay hidden. [PlateRibbonAudit](game/tests/PlateRibbonAudit.gd) and [VillageEchoesAudit](game/tests/VillageEchoesAudit.gd) follow the same discoveries into the journal and village.
- **Reading the clocks.** Journey logs report elapsed, playable and moving or combat time. They help compare routes between builds. A shorter run can pass. The optional new-save playtest report records the player's actual level and purchases at the time of the snapshot.
- **Routes and reading.** `HighLineAudit` checks the high and low approaches across all five circuits. `BellRunAudit` plays each moving bell puzzle in both directions. `JournalImprintAudit` checks plate previews, unread order, and opening the right page at 8, 60, and 120 FPS. Each input or frame-rate variant counts as a separate run in the final tally.
- **Full-campaign & endgame journeys.** `HomecomingAudit` (gamepad, keyboard, and chamber rematches), `GrandTourAudit`, `WhiteNightAudit`, and `HearthAudit` drive a fresh slot from the cabin through all 371 rooms, 72 chronicle pages, 23 achievements, both flag runs, the Bronze Cantor, all five glass plates, all three ending tiers, the three-form White Night climax, and the aurora cabin shutter.
- **Edition, post-road & frame-rate checks.** `BellChronicleAudit` checks legacy save display compatibility, stitched spreads, and dual village-bell replies across 8, 60, and 120 FPS; `PostRunAudit` checks continuous and resumed runs across the opening post road and glacier locks at 8 and 60 FPS; `PackLedgerAudit` and `RefitJourneyAudit` verify backpack accounting, two-way home visits, and artisan refits; `WindPaceAudit` verifies identical ski trajectories across 30, 60, and 120 FPS; `CourseRunAudit` validates takeoff momentum and edge springs across keyboard, D-pad, and partial analog stick at 8 and 60 FPS.
- **Combat & roster animation checks.** The animation suite samples all 19 patrol species, five regional elites, four lockkeepers, and the White Night tempest in their native terrain—verifying sword impacts, follow-through replies, reflected ice balls, posture breaks, recovery frames, and three-bus audio cues.
- **Contact and save checks.** `BodyContactAudit` checks 30 encounter types and verifies helmet absorption, lost health and overkill on a lethal impact. `CampaignLifecycleAudit` covers corrupt slots, interrupted saves and checkpoint recovery across locked regions.

</details>

## Check an export

Run [`verify_release.gd`](game/tools/verify_release.gd) from an empty directory with the absolute path to a `.pck` file. This keeps the source assets out of the pack lookup.

For isolated WebGL previews you’ll need the matching Godot export templates, Node.js, `playwright-core` and Chrome. The preview tool exports each requested map from a temporary project and checks the pack before taking screenshots.

```bash
node game/tools/preview_web.cjs /tmp/ski-preview TestMap GlacierMaze
```

## Assets and local reports

- **Music & audio (`render_score.py`, `render_feature_music.py`, `trail_variations.py`, `trail_atmospheres.py`, `build_audio_assets.py`).** Build all 27 `.ogg` tracks/stingers and 25 `.wav` foley/combat assets.
- **Typography.** `build_heading_font.py` builds `MaShanZheng-Chapters.ttf` with custom `瞭`, `·` and `→` glyphs. `build_text_font.py` builds `NotoSansSC-Trail.otf`. The campaign runner checks both subsets before importing the game.
- **Web.** [`mountain.html`](game/tools/export/mountain.html) handles the loading screen and Web Audio sample cleanup. The trial export does not install an offline service worker.
- **Atlases (`pack_rider_motion.py`, `pack_vault_lynx.py`, `pack_patrol_sentry.py`, `pack_alpine_cast.py`, `build_generated_atlases.py`).** Build OpenCV DIS optical-flow motion atlases, boot-pivot registrations, terrain strata, and foreground sheets.
- **Local playtest telemetry (`PlaytestTelemetry`).** Debug and `playtest` builds write session reports and contact totals under `user://playtests`. Standard release builds skip these reports.
