<div align="center">

# SKI KNIGHT · 踏雪骑士

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6.2-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6.2">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="GDScript">
  <img src="https://img.shields.io/badge/World-19%20Maps%20%C2%B7%20371%20Rooms-3A7CA5" alt="19 maps and 371 rooms">
  <img src="https://img.shields.io/badge/Chronicle-72%20Pages%20%C2%B7%2023%20Medals-8C6D46" alt="72 chronicle pages and 23 medals">
  <a href="https://github.com/Phyll1s0/SKI-KNIGHT/actions/workflows/checks.yml"><img src="https://github.com/Phyll1s0/SKI-KNIGHT/actions/workflows/checks.yml/badge.svg?branch=main" alt="Repository checks"></a>
</p>

<p>
  <a href="#skiing">Skiing &amp; Swordplay</a> &middot;
  <a href="#world">The Mountain</a> &middot;
  <a href="#maps">Maps &amp; Duels</a> &middot;
  <a href="#systems">Gear &amp; Chronicle</a> &middot;
  <a href="#play">Play</a> &middot;
  <a href="#development">Development</a>
</p>

<img src="images/title-screen.webp" alt="SKI KNIGHT (踏雪骑士) 1080p title screen in Godot 4.6.2" width="100%">

<sub>All screenshots below are 1080p in-engine captures from Godot 4.6.2 (Simplified Chinese interface).</sub>

</div>

The soup is still warm on the stove. Beside the brass bell, a note says your mentor's medicine sled stopped short of the first lock—and the bell at home never rang through the night.

Carve downhill to turn speed into sword strikes, ice parries, and edge springs. Follow the sled tracks across **19 connected maps (371 rooms)**, bind **72 chronicle pages** and **five glass plates**, and uncover what waits beyond the pass.

> **Mountain Dispatch *(Redacted)*** — Four locks seal the ascent: **Lan Zhao** (`第一锁`), **`████`** (`第二锁`), **`████`** (`第三锁`), and **`██████`** (`最后一扇门`). What stirs beneath the snow as **`████`**—and how the village greets your return—is left for the climb.

<a id="skiing"></a>
## Skiing & Swordplay

Build Snowflow on the downhill, brake to bank that momentum for a boosted cut or edge spring, and deflect incoming ice into a riposte.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="images/intro-cabin.webp" alt="Dawn cabin with the stove, skis, and sealed note" width="100%"><br>
      <sub><b>Dawn Cabin</b> · Warm soup, old goggles, and a quiet bell</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/snow-entrance.webp" alt="Carving across Northridge Pass on twin skis" width="100%"><br>
      <sub><b>Snowflow</b> · Downhill speed charges the blade</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/heel-brake.webp" alt="Braking hard on snow to store momentum" width="100%"><br>
      <sub><b>Heel Brake</b> · Carry speed into a stop</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/ridge-cut.webp" alt="Mid-slope sword strike across the ridge" width="100%"><br>
      <sub><b>Ridge Cut</b> · Spend momentum on steel</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/mail-jump.webp" alt="High-line jump above Northridge Pass" width="100%"><br>
      <sub><b>Edge Spring</b> · Trade a strike for reach</sub>
    </td>
  </tr>
</table>

<a id="world"></a>
## Across the Mountain

Five acts, five multi-line circuits, two cross-divide corridors, and a foothill village that remembers what you light, deliver, and refit.

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/foothill-village.webp" alt="Foothill Village at dawn" width="100%"><br>
      <sub><b>Foothill Village</b> · 山脚村庄</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/mail-viaduct.webp" alt="Northridge Pass mail viaduct" width="100%"><br>
      <sub><b>Northridge Pass</b> · 北岭山口</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/lamp-oil.webp" alt="Cedar Post Road lamp-oil slope" width="100%"><br>
      <sub><b>Cedar Post Road</b> · 灯油坡</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/glacier-ice.webp" alt="Starfrost Glacier weighbridge and cyan ice" width="100%"><br>
      <sub><b>Starfrost Glacier</b> · 星霜冰川</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/glacier-balloon.webp" alt="East Cirque survey balloon above the mist" width="100%"><br>
      <sub><b>East Cirque</b> · 东冰斗</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/signal-hill.webp" alt="Glacier Aqueduct signal hill" width="100%"><br>
      <sub><b>Glacier Aqueduct</b> · 冰川引水</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/survey-lake.webp" alt="Survey Lake cracked ice and wheelhouse" width="100%"><br>
      <sub><b>Survey Lake</b> · 测雪湖盆</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/cloud-spokes.webp" alt="Wind Abbey cloud spokes ridge" width="100%"><br>
      <sub><b>Wind Abbey</b> · 拨云西翼</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/wind-abbey.webp" alt="Wind Abbey stone arch and glacier spire" width="100%"><br>
      <sub><b>Wind Abbey</b> · 风轮修院</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="images/ice-cave.webp" alt="Deepwell Ice Cave lit by a blue lantern" width="100%"><br>
      <sub><b>Deepwell Ice Cave</b> · 深井冰窟</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/fire-slope.webp" alt="Highland switchback circuit slope" width="100%"><br>
      <sub><b>Highland Circuit</b> · 折返火线</sub>
    </td>
  </tr>
</table>

<a id="maps"></a>
## Zero-HUD Duels & Elevation Atlas

No boss health bars, no enemy radar. Hold `Tab` for the pocket map, or open `M` to compare switchback elevations in gold and blue ink.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="images/star-vault-lynx.webp" alt="Facing first lockkeeper Lan Zhao in Starfrost Vault without a boss HUD" width="100%"><br>
      <sub><b>First Lock · Lan Zhao</b> · Zero-HUD combat inside Starfrost Vault</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/cirque-pocket-map.webp" alt="Hold-to-peek pocket map in East Cirque" width="100%"><br>
      <sub><b>Pocket Map</b> · Hold <code>Tab</code> to glance at inked slopes without pausing</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/region-map.webp" alt="Regional mountain atlas with traced gold route" width="100%"><br>
      <sub><b>Regional Atlas</b> · 星霜冰川测绘图</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/lamp-oil-elevation.webp" alt="Multi-layer elevation map of Lamp Oil Slope" width="100%"><br>
      <sub><b>Switchback Layers</b> · 灯油坡高程</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/cirque-elevation.webp" alt="Side-elevation view of East Cirque" width="100%"><br>
      <sub><b>Cirque Survey</b> · 东冰斗高程</sub>
    </td>
  </tr>
</table>

<a id="systems"></a>
## Gear, Oaths & Bell Chronicle

Refit skis, helmet, goggles, suit, and sword at mountain workshops; pin **15 Snow Oaths** at campfires; bind **72 chronicle pages** and track **23 medals** across five save slots.

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/trail-kit.webp" alt="Field Kit screen showing gear and oaths" width="100%"><br>
      <sub><b>Field Kit</b> · 随身雪具与招式</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/patrol-helmet.webp" alt="Alpine Patrol Helmet detail page" width="100%"><br>
      <sub><b>Gear Details</b> · 巡山雪盔详情</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/ski-artisan.webp" alt="Artisan refit bench" width="100%"><br>
      <sub><b>Artisan Bench</b> · 雪具改良与锻剑</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/outfitter-ledger.webp" alt="Pack-Sled Merchant ledger" width="100%"><br>
      <sub><b>Outfitter Ledger</b> · 驮橇行商货单</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/snow-oath-clasp.webp" alt="Snow Oath brooch clasp menu" width="100%"><br>
      <sub><b>Snow Oaths</b> · 雪誓徽记</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/story-log-plate.webp" alt="Bell Chronicle page index and letter" width="100%"><br>
      <sub><b>Bell Chronicle</b> · 回铃手记</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/journey-folio.webp" alt="Travel Folio showing mountain vista and gear" width="100%"><br>
      <sub><b>Travel Folio</b> · 山行手记</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/trail-pack.webp" alt="Backpack with wax, parts, and keepsakes" width="100%"><br>
      <sub><b>Backpack</b> · 随身背包</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/summit-medals.webp" alt="Enamel achievement folio with secret echoes sealed" width="100%"><br>
      <sub><b>Achievements</b> · 雪山成就</sub>
    </td>
  </tr>
</table>

<a id="play"></a>
## Play Locally

Open [`project.godot`](project.godot) in **Godot 4.6.2** (standard edition), let the first import finish, and press **F5**. **开始游戏** opens the five-slot journey book (`01–03` / `04–05`).

```sh
git clone https://github.com/Phyll1s0/SKI-KNIGHT.git
cd SKI-KNIGHT
godot --editor --path .
```

| Action | Keyboard | Gamepad |
| :--- | :--- | :--- |
| Ski / Jump / Double Jump | `A` `D` / `Space` | Left Stick / `A` |
| Brake / Carving Dash / Edge Spring | `S` (hold at speed + direction + `Space`) | `RT` or `L3` |
| Sword / Technique (`招式`) / Interact | `J` / `K` / `F` | `X` / `Y` / `B` |
| Pocket Map / Atlas / Chronicle / Kit / Pack | Hold `Tab` / `M` / `N` / `I` / `B` | Hold `R3` / `Back` / D-Pad / `LT` |

## Development

- **Layout:** [`scenes/`](scenes) & [`scripts/`](scripts) (maps, circuits, combat, UI) · [`autoload/`](autoload) (saves, oaths, gear, audio) · [`tools/`](tools) (fonts, music, atlases, verification).
- **Quick check (no Godot needed):** `python3 tools/check_repo.py`
- **Campaign & font suites:** `python3 tools/verify_campaign.py` (Godot 4.6.2 on `PATH`, plus `uv` or `fonttools==4.63.0`).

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
