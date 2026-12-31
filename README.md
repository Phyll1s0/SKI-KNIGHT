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

<img src="images/title-screen.webp" alt="SKI KNIGHT (踏雪骑士) 1080p title screen" width="100%">

</div>

The soup is still warm on the stove. Beside the brass bell, a note says your mentor's medicine sled stopped short of the first lock—and the bell at home never rang through the night.

Carve downhill to turn speed into sword strikes, ice parries, and edge springs across **19 connected maps (371 rooms)**.

> **Mountain Dispatch *(Redacted)*** — Four locks seal the climb: **Lan Zhao** (`第一锁`), **`████`** (`第二锁`), **`████`** (`第三锁`), and **`██████`** (`最后一扇门`). What stirs beneath the snow as **`████`**—and how the village greets your return—is left for the climb.

## Quick Start

1. **Download the app** from [**GitHub Releases**](https://github.com/Phyll1s0/SKI-KNIGHT/releases) (`SKI KNIGHT.app` for macOS, `Skiknight.exe` for Windows, or Linux), unzip, and launch. *(Simplified Chinese UI; no Godot install required.)*
2. **Core controls:** `A`/`D` ski · `Space` jump · `S` brake & bank momentum · `J` sword / parry ice · `F` interact · hold `Tab` pocket map. *(Full gamepad support included.)*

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

Wait for the initial import and press **F5** to play, or use [`export_presets.cfg`](export_presets.cfg) to export macOS, Windows, Linux, and Web builds. Run `python3 tools/check_repo.py` for lightweight checks, or `python3 tools/verify_campaign.py` for the full headless suite.

</details>

## Skiing & Swordplay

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

## Across the Mountain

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

## Zero-HUD Duels, Maps & Chronicle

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

---

<div align="center">
  <sub>
    Typography: <a href="assets/fonts/LICENSE.MaShanZheng.txt">MaShanZheng-Chapters</a> &middot;
    <a href="assets/fonts/LICENSE.noto-cjk.txt">SkiKnight-Menu</a> &middot;
    <a href="assets/fonts/LICENSE.noto-cjk.txt">NotoSansSC-Trail</a> &middot;
    Title icon uses the <a href="https://brand.github.com/foundations/logo">GitHub Invertocat</a>
  </sub><br><br>
  <b><a href="https://phyll1s0.com/posts/ski-knight">Read the SKI KNIGHT dev journal on phyll1s0.com →</a></b>
</div>
