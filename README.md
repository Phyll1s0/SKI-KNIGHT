<div align="center">

# SKI KNIGHT

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/World-19%20Maps%20%C2%B7%20371%20Rooms-3A7CA5" alt="19 maps and 371 rooms across five acts, five circuits, and village">
  <img src="https://img.shields.io/badge/Chronicle-72%20Pages%20%C2%B7%2023%20Medals-8C6D46" alt="72 bound chronicle pages and 23 achievements across two pages">
</p>

<p>
  <a href="#run">Play locally</a> &middot;
  <a href="CONTROLS.md">Controls</a> &middot;
  <a href="MOUNTAIN.md">Mountain</a> &middot;
  <a href="SOUNDTRACK.md">Soundtrack</a> &middot;
  <a href="#screenshots">Screenshots</a> &middot;
  <a href="DEVELOPMENT.md">Development</a>
</p>

<img src="docs/blog/images/mountain-at-dawn.png" alt="SKI KNIGHT mountain environment artwork at dawn" width="100%">

<sub>Project environment artwork. In-engine screenshots below.</sub>

</div>

<a id="gameplay"></a>

The soup is still warm on the stove. Next to a brass bell, a note says your mentor’s medicine sled stopped short of the first lock. Lan Zhao has never left that bell ringing through the night.

In **SKI KNIGHT** (滑雪骑士), you can spend the speed from a downhill run on a sword strike or a jump to a higher ledge. Follow the sled tracks across **19 connected maps**, face four lockkeepers and piece together a story from letters and glass plates. Your route back to the village can change how the journey ends.

![The knight carving across the sunlit Northridge Pass ridge on twin skis with the brass-and-ink trail gauge](docs/blog/images/snow-entrance.webp)

<a id="run"></a>
## Play locally

Open [`game/project.godot`](game/project.godot) in **Godot 4.6.2** (standard edition). Let the first import finish and press **F5**. If `godot` is on your path, you can open the editor from a terminal.

```sh
git clone https://github.com/Phyll1s0/SKI-KNIGHT.git
cd SKI-KNIGHT
godot --editor --path game
```

After import, `godot --path game` launches the game directly. The interface is in Simplified Chinese. Pick an empty save slot to start, then follow the path from the cabin into the village.

<a id="controls"></a>
**[Controls and first turns](CONTROLS.md)** · Steer with `A` and `D`, brake with `S`, jump with `Space`, swing with `J` and interact with `F`. The guide also covers Xbox-style controls and the five save slots.

<a id="the-mountain"></a>
<a id="maps"></a>
<a id="five-act-switchbacks"></a>
**[The mountain](MOUNTAIN.md)** · Hold `Tab` for a quick look at your tracks or open `M` to compare elevations. The [five-act guide · 五幕山路](MOUNTAIN.md#five-act-switchbacks) includes optional clues for the village album.

<a id="soundtrack"></a>
**[Soundtrack and audio](SOUNDTRACK.md)** · Listen to the music for each region and see how it changes during a duel.

<a id="screenshots"></a>
## Screenshots

| Act IV · Deepwell Ice Cave | Act V · Crown Summit & Aurora |
| :---: | :---: |
| ![The knight skiing through a dark glacial cavern illuminated by a glowing blue lantern and frost formations](docs/blog/images/ice-cave.webp) | ![The knight carving past a moon-crested stone archway beneath green auroras and alpenglow ruins](docs/blog/images/snowy-peak.webp) |
| Deep sapphire caverns lit by blue lanterns and Nightglow Goggles. | High-altitude lunar ruins, sweeping auroras, and ridge patrols. |

| Windwheel Abbey Circuit | Moon Traverse Circuit |
| :---: | :---: |
| ![The knight carving past a lantern-lit stone archway and towering cyan glacier spire in mountain mist](docs/blog/images/wind-abbey.webp) | ![The knight carving through the Moon Traverse circuit under a crescent moon, aurora, and shooting star](docs/blog/images/moon-traverse.webp) |
| Mist-veiled stone arches and glacier spires along the Windwheel Abbey circuit. | Crescent moon, aurora skies, and shooting stars across the Moon Traverse circuit. |

<details>
<summary>See the pocket map, lockkeeper duels and equipment screens (late-game spoilers)</summary>

| East Cirque · Pocket Map | Wind-Eye Chapel · Herzen |
| :---: | :---: |
| ![The knight at the painted East Cirque expedition tent with the dark pocket map open](docs/blog/images/cirque-pocket-map.webp) | ![The knight inside the vaulted stone Wind-Eye Chapel](docs/blog/images/wind-chapel-guard.webp) |
| Hold `Tab` to glance at inked slopes and visited marks. Release to stow. | Vaulted stone chapel duel without HUD bars. |

| Chain Crucible · Orma | Crownless Sanctum · Snow King |
| :---: | :---: |
| ![The knight facing Orma beneath the giant chain drum in the Chain Crucible](docs/blog/images/chain-crucible-giant.webp) | ![The knight facing the Snow King in the Crownless Sanctum above an astrolabe ice floor](docs/blog/images/crown-sanctum-king.webp) |
| Subterranean chain drum, iron floor, and sweeping tether strikes. | Broken hanging crown and engraved astrolabe beneath the summit ice. |

| Snow Oath Brooch Clasp | Mountain Achievements |
| :---: | :---: |
| ![Snow Oath menu showing nine gilded brooches in three discipline rows and the top slot clasp](docs/blog/images/snow-oath-clasp.webp) | ![Enamel achievement folio showing earned badges with the first lockkeeper selected and secret echoes sealed](docs/blog/images/summit-medals.webp) |
| Fifteen brooches across Control, Melee, and Exploration. Three are held by optional sentinels on side trails. | Twenty-three enamel medals across two pages, tracked across all five save slots. |

</details>

<details>
<summary><strong>Character Action Reference Artwork</strong></summary>

![The heroine's standing, skiing, braking, jumping, and combat poses](docs/blog/images/heroine-actions.png)

*Action reference sheet (not a gameplay screenshot). The runtime rider uses an optical-flow 60-frame motion atlas (`alpine_rider_motion.webp`) paired with collar/wrist motion smoothing (`RiderBend.gdshader`), slope-reactive procedural twin skis (`TwinSkis.gd`), blade-tip slash ribbons, an unlockable dawn-blonde hair appearance, and the commemorative red scarf (`NorthScarf.gd`).*

</details>

<a id="architecture"></a>
## Development

[Find the gameplay code, run focused tests and preview an export](DEVELOPMENT.md). The Godot project lives in [`game/`](game/). The [screenshots](docs/blog/images) are kept separately.

The game uses [`MaShanZheng-Chapters.ttf`](game/assets/fonts/LICENSE.MaShanZheng.txt) for headings and [`NotoSansSC-Trail.otf`](game/assets/fonts/LICENSE.noto-cjk.txt) for body text. The [audio credits](SOUNDTRACK.md#credits) cover the instruments used for the score.

**[Read the SKI KNIGHT dev journal on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
