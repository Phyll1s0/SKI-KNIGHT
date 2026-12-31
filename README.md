<div align="center">

# SKI KNIGHT · 踏雪骑士

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure built in Godot 4.

<p>
  <a href="https://github.com/Phyll1s0/SKI-KNIGHT/releases"><img src="https://img.shields.io/badge/Download-macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-2D6A4F?style=for-the-badge" alt="Download from GitHub Releases"></a>
</p>

<p>
  <img src="https://img.shields.io/badge/Godot-4.6.2-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6.2">
  <img src="https://img.shields.io/badge/World-19%20Maps%20%C2%B7%20371%20Rooms-3A7CA5" alt="19 maps and 371 rooms">
  <img src="https://img.shields.io/badge/Chronicle-72%20Pages%20%C2%B7%2023%20Medals-8C6D46" alt="72 chronicle pages and 23 medals">
  <a href="https://github.com/Phyll1s0/SKI-KNIGHT/actions/workflows/checks.yml"><img src="https://github.com/Phyll1s0/SKI-KNIGHT/actions/workflows/checks.yml/badge.svg?branch=main" alt="Repository checks"></a>
</p>

<p>
  <a href="#quick-start">Quick Start</a> &middot;
  <a href="#skiing">Skiing &amp; Swordplay</a> &middot;
  <a href="#mountain">The Mountain</a> &middot;
  <a href="#systems">Duels, Maps &amp; Chronicle</a> &middot;
  <a href="#development">Development</a>
</p>

<img src="images/title-screen.webp" alt="SKI KNIGHT (踏雪骑士) 1080p title screen" width="100%">

</div>

The soup is still warm on the stove. Beside the brass bell, a note says your mentor's medicine sled stopped short of the first lock—and the bell at home never rang through the night.

In **SKI KNIGHT** (`踏雪骑士`), downhill momentum powers your sword and carries across stops. Follow the sled tracks across **19 connected maps (371 rooms)**, chart slopes by skiing them, and piece together what happened on the mountain through working receipts, letters, and photographic glass plates.

> **Mountain Dispatch *(Redacted)*** — Four locks seal the climb: **Lan Zhao** (`第一锁`), **`████`** (`第二锁`), **`████`** (`第三锁`), and **`██████`** (`最后一扇门`). What stirs beneath the snow as **`████`**—and how the village greets your return—is left for the climb.

## Quick Start

1. **Download the desktop build** from [**GitHub Releases**](https://github.com/Phyll1s0/SKI-KNIGHT/releases) (`SKI KNIGHT.app` for macOS, `Skiknight.exe` for Windows, or Linux), unzip, and launch. *(Simplified Chinese interface; no Godot install required.)*
2. **Core controls:** `A`/`D` ski · `Space` jump · `S` brake & bank momentum · `J` sword / parry ice · `F` interact · hold `Tab` pocket map. *(Full keyboard remapping and gamepad support included.)*

<details>
<summary>Full controls (Keyboard &amp; Gamepad)</summary>

| Action | Keyboard | Gamepad |
| :--- | :--- | :--- |
| Ski / Jump / Double Jump | `A` `D` / `Space` | Left Stick / `A` |
| Brake / Carving Dash / Edge Spring | `S` (hold at speed + direction + `Space`) | `RT` or `L3` |
| Sword / Ice Parry / Technique (`招式`) | `J` / `K` | `X` / `Y` |
| Interact / Pocket Map / Atlas | `F` / Hold `Tab` / `M` | `B` / Hold `R3` / `Back` |
| Chronicle / Field Kit / Pack / Pause | `N` / `I` / `B` / `Esc` | D-Pad / `LT` / `Start` |

</details>

<details>
<summary>Run or export from source (Godot 4.6.2)</summary>

```sh
git clone https://github.com/Phyll1s0/SKI-KNIGHT.git
cd SKI-KNIGHT
godot --editor --path .
```

Wait for the first import to finish and press **F5** (or run `godot --path .` afterward). Use [`export_presets.cfg`](export_presets.cfg) to export macOS, Windows, Linux, or Web builds.

</details>

<a id="skiing"></a>
## Skiing & Swordplay

- **Carry speed into a stop.** Crossing **60%** and **85%** of top speed builds two tiers of **Snowflow** for heavier sword cuts. Braking on the ground holds that stored speed under the gauge for **0.78 seconds** (extendable in Options): swing to land a boosted cut from a standstill, or hold brake and press direction + Jump for an **edge spring** across wide gaps.
- **Deflect incoming ice.** Swing as a frost shot meets your blade to send it back and light the same carry window for a riposte or spring—freezing an ice turret's lens shut for **2.4 seconds** on a return hit. Tap the bell on the first pass to practice against a harmless snowball.
- **Four techniques reshape the slopes.** Unlock **Parallel Skiing** (`平行式`, faster top speed and ice braking), **Ice Blade** (`冰刃`, ranged frost slash—doubled diagonally with Nightglow Goggles), **Back Flip** (`后空翻`, double jump), and **Carving** (`卡宾`, instant all-surface braking and a momentum-preserving dash).

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/heel-brake.webp" alt="Braking hard on snow to bank Snowflow momentum" width="100%"><br>
      <sub><b>Heel Brake</b> · Carry downhill speed into a stop</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/ridge-cut.webp" alt="Boosted sword cut across a sunlit mountain ridge" width="100%"><br>
      <sub><b>Ridge Cut</b> · Spend stored momentum on steel</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/mail-jump.webp" alt="Edge spring leap above Northridge Pass" width="100%"><br>
      <sub><b>Edge Spring</b> · Trade a strike for horizontal reach</sub>
    </td>
  </tr>
</table>

<a id="mountain"></a>
## Across the Mountain

The climb spans **five main acts** (*Northridge Pass*, *Starfrost Glacier*, *Windbreak Ridge*, *Deepwell Ice Cave*, and *Crown Summit*) folded together with **five outlying patrol circuits** (*Cedar Post Road*, *Glacier Aqueduct*, *Windwheel Abbey*, *Under-Shaft Chime Fault*, and *Crescent Moon Traverse*).

- **Multi-line slopes and switchbacks.** Across the five circuits, 59 ridge rooms and 159 branching rooms stack upper bridges, windwheel sails, and foundry catwalks above lower snow runs. Five hidden switchback rooms mark turns with knotted cords instead of arrows.
- **Wells, flag runs, and steam coaches.** Three vertical **Mountain Wells** climb into elite-guarded Summit Workshops for permanent gear fittings; two aerial flag runs plant blue safety flags before every gap; small **steam return coaches** carry you back to each circuit's trailhead once discovered.
- **A two-way village home.** The dawn cabin road stays open in both directions so you can ski back to Foothill Village to refit gear with the smith, ship five circuit parcels downhill for a child's sled, and pair glass plates with keepsakes at the drying rack.

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-amber-pines.webp" alt="Amber-lit pine slope on Cedar Post Road" width="100%"><br>
      <sub><b>Cedar Post Road</b> · 雪松邮路</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-aqueduct.webp" alt="Hollow glacier aqueduct spanning ice cliffs" width="100%"><br>
      <sub><b>Glacier Aqueduct</b> · 中空渡槽</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-dye-yard.webp" alt="Cloth drying yard inside Windwheel Abbey" width="100%"><br>
      <sub><b>Windwheel Abbey</b> · 晒布场</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-molten-ore.webp" alt="Molten ore channels inside the subterranean foundry" width="100%"><br>
      <sub><b>Subterranean Foundry</b> · 融金槽</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-conservatory.webp" alt="Glass conservatory on the upper mountain" width="100%"><br>
      <sub><b>Mountain Conservatory</b> · 观象玻璃阁</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/foothill-village.webp" alt="Foothill Village at dawn" width="100%"><br>
      <sub><b>Foothill Village</b> · 山脚村庄</sub>
    </td>
  </tr>
</table>

<img src="images/art-pass-bell.webp" alt="Mountain pass bell painting overlooking snowy ridges" width="100%">

<a id="systems"></a>
## Zero-HUD Duels, Maps & Chronicle

- **Zero-HUD lockkeepers and regional patrols.** Four chambered lockkeepers and 19 regular patrol species telegraph attacks through posture, frost gathers, wind gusts, and steel clashes—no boss health bars and no floating prompts. Losing a chamber duel returns you straight outside its door without moving your camp.
- **Visited-only elevation maps.** No enemy radar and no room item checklists. Both the hold-to-peek pocket map (`Tab`) and regional atlas (`M`) ink only the `96×72` terrain cells your skis have crossed—using gold ink for your active snow layer, blue ink for other visited switchback tiers, and hover previews on paired cave mouths.
- **Bell Chronicle, gear, and Snow Oaths.** **72 numbered pages** bind by volume regardless of discovery order and stitch into illustrated spreads alongside **five glass plates**. Refit five permanent gear pieces with counted mountain materials, pin **15 Snow Oath brooches** across Control, Melee, and Exploration at campfires, and track **23 achievements** across five save slots.

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/star-vault-lynx.webp" alt="Zero-HUD duel against first lockkeeper Lan Zhao" width="100%"><br>
      <sub><b>First Lock · Lan Zhao</b> · No boss health bar</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/region-map.webp" alt="Visited-only regional mountain atlas" width="100%"><br>
      <sub><b>Elevation Atlas</b> · Only inks snow you skied</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/story-log-plate.webp" alt="Bell Chronicle bound pages and glass plate" width="100%"><br>
      <sub><b>Bell Chronicle</b> · 72 pages &amp; 5 glass plates</sub>
    </td>
  </tr>
</table>

## Development

- **Project layout:** [`scenes/`](scenes) & [`scripts/`](scripts) hold maps, circuits, combat, UI, and 43 custom shaders; [`autoload/`](autoload) manages saves, story state, gear, oaths, and audio; [`tools/`](tools) builds the three font subsets, **27 original music tracks**, **25 deterministic WAV effects**, optical-flow motion atlases, and verification suites.
- **Lightweight CI check (no Godot needed):** `python3 tools/check_repo.py` verifies all 2,679 `res://` paths against Git, JSON/Python syntax, and local README links.
- **Headless Godot QA suite:** `python3 tools/verify_campaign.py` runs **128 audit scripts** across disposable save profiles (requires Godot 4.6.2 on `PATH`, plus `uv` or `fonttools==4.63.0`).

---

<div align="center">
  <sub>
    Typography: <a href="assets/fonts/LICENSE.MaShanZheng.txt">MaShanZheng-Chapters</a> (Chinese brush) &middot;
    <a href="assets/fonts/LICENSE.noto-cjk.txt">SkiKnight-Menu</a> (Noto Serif Latin/numerals) &middot;
    <a href="assets/fonts/LICENSE.noto-cjk.txt">NotoSansSC-Trail</a> &middot;
    Title icon uses the <a href="https://brand.github.com/foundations/logo">GitHub Invertocat</a>
  </sub><br><br>
  <b><a href="https://phyll1s0.com/posts/ski-knight">Read the SKI KNIGHT dev journal on phyll1s0.com →</a></b>
</div>
