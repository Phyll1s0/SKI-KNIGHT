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
  <a href="#paintings">Paintings</a> &middot;
  <a href="#skiing">Skiing &amp; Swordplay</a> &middot;
  <a href="#scenes">Scenes</a> &middot;
  <a href="#patrols">Patrols &amp; Maps</a> &middot;
  <a href="#systems">Gear &amp; Chronicle</a> &middot;
  <a href="#play">Play</a> &middot;
  <a href="#development">Development</a>
</p>

<img src="images/title-screen.webp" alt="SKI KNIGHT (踏雪骑士) 1080p title screen in Godot 4.6.2" width="100%">

<sub>All screenshots below are 1080p in-engine captures from Godot 4.6.2, alongside native-aspect mountain paintings (Simplified Chinese interface).</sub>

</div>

The soup is still warm on the stove. Beside the brass bell, a note says your mentor's medicine sled stopped short of the first lock—and the bell at home never rang through the night.

Carve downhill to turn speed into sword strikes, ice parries, and edge springs. Follow the sled tracks across **19 connected maps (371 rooms)**, bind **72 chronicle pages** and **five glass plates**, and uncover what waits beyond the pass.

> **Mountain Dispatch *(Redacted)*** — Four locks seal the ascent: **Lan Zhao** (`第一锁`), **`████`** (`第二锁`), **`████`** (`第三锁`), and **`██████`** (`最后一扇门`). What stirs beneath the snow as **`████`**—and how the village greets your return—is left for the climb.

<a id="paintings"></a>
## Mountain Paintings

Seven native-aspect paintings drawn for the passes, cableways, foundries, and alpine stations along the climb.

<img src="images/art-pass-bell.webp" alt="Mountain pass bell artwork overlooking snowy ridges" width="100%">

<table>
  <tr>
    <td align="center" width="50%">
      <img src="images/art-cableway.webp" alt="Sunrise cableway painting above cedar peaks" width="100%"><br>
      <sub><b>Sunrise Cableway</b> · 朝日索道</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/art-bell-foundry.webp" alt="Subterranean blue bell foundry painting" width="100%"><br>
      <sub><b>Bell Foundry</b> · 铸钟炉房</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="images/art-rescue-post.webp" alt="Alpine rescue post painting in mountain snow" width="100%"><br>
      <sub><b>Alpine Rescue Post</b> · 山腰旧站</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/art-winter-window.webp" alt="Warm winter window looking onto snow" width="100%"><br>
      <sub><b>Winter Window</b> · 寒冬暖窗</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="images/art-eye-of-the-storm.webp" alt="Storm sky painting over high alpine peaks" width="100%"><br>
      <sub><b>Eye of the Storm</b> · 高脊风眼</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/art-five-stations.webp" alt="Five mountain stations at dawn painting" width="100%"><br>
      <sub><b>Five Stations at Dawn</b> · 破晓五站</sub>
    </td>
  </tr>
</table>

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
</table>

<table>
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

<a id="scenes"></a>
## Scene Studies Across the Mountain

HUD-free captures across the five acts, outlying patrol circuits, aqueducts, windwheel lofts, subterranean foundries, and high observatories.

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-amber-pines.webp" alt="Amber-lit pine slope on the Cedar Post Road" width="100%"><br>
      <sub><b>Amber Pines</b> · 松林邮路</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-lake-lantern.webp" alt="Lantern beside a frozen mountain lake" width="100%"><br>
      <sub><b>Lake Lantern</b> · 望月湖肩</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-train.webp" alt="Steam return coach on a mountain siding" width="100%"><br>
      <sub><b>Return Coach</b> · 返程邮车</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-aqueduct.webp" alt="Hollow glacier aqueduct spanning snow cliffs" width="100%"><br>
      <sub><b>Hollow Aqueduct</b> · 中空渡槽</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-harbour.webp" alt="Frozen alpine harbour and timber piers" width="100%"><br>
      <sub><b>Frozen Harbour</b> · 冻浦码头</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-water-clock.webp" alt="Tidal water clock mechanism in Glacier Aqueduct" width="100%"><br>
      <sub><b>Tidal Water Clock</b> · 潮水钟盘</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-porch.webp" alt="Boreal porch of Windwheel Abbey" width="100%"><br>
      <sub><b>Boreal Porch</b> · 修院北檐</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-dye-yard.webp" alt="Cloth drying yard inside Windwheel Abbey" width="100%"><br>
      <sub><b>Dyer's Yard</b> · 晒布场</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-paper-kite.webp" alt="Paper kite pass above highland clouds" width="100%"><br>
      <sub><b>Paper Kite Pass</b> · 天灯垭口</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-molten-ore.webp" alt="Molten ore channels inside the subterranean foundry" width="100%"><br>
      <sub><b>Molten Ore Basin</b> · 融金槽</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-pendulum.webp" alt="Swinging pendulum hammers in the bronze foundry" width="100%"><br>
      <sub><b>Pendulum Hall</b> · 铸钟摆锤</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-wave.webp" alt="Frozen ice wave arching over a snow channel" width="100%"><br>
      <sub><b>Frozen Wave</b> · 满潮冰浪</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-conservatory.webp" alt="Glass conservatory perched on the upper mountain" width="100%"><br>
      <sub><b>Mountain Conservatory</b> · 观象玻璃阁</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-moon-arcade.webp" alt="Moonlit stone arcade along Crescent Moon Traverse" width="100%"><br>
      <sub><b>Moon Arcade</b> · 星仪回廊</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-star-rings.webp" alt="Brass astrolabe rings on a high snowy ridge" width="100%"><br>
      <sub><b>Star Rings</b> · 铜弧山脊</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/foothill-village.webp" alt="Foothill Village at dawn" width="100%"><br>
      <sub><b>Foothill Village</b> · 山脚村庄</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/glacier-ice.webp" alt="Starfrost Glacier weighbridge and cyan ice" width="100%"><br>
      <sub><b>Starfrost Glacier</b> · 星霜冰川</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/glacier-balloon.webp" alt="East Cirque survey balloon above the mist" width="100%"><br>
      <sub><b>East Cirque</b> · 东冰斗探空台</sub>
    </td>
  </tr>
</table>

<a id="patrols"></a>
## Patrols, Zero-HUD Duels & Maps

Read every foe directly off snow spray, wind gusts, and steel—no boss health bars and no enemy radar. Hold `Tab` for the pocket map, or open `M` to compare switchback elevations in gold and blue ink.

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-ibex.webp" alt="Bell-wearing ibex patrol on an alpine slope" width="100%"><br>
      <sub><b>Bell Ibex</b> · 系铃岩羊</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-ice-cat.webp" alt="Ice cat stalking across blue glacier ice" width="100%"><br>
      <sub><b>Ice Cat</b> · 冰猫</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-kite-herald.webp" alt="Kite Herald riding highland crosswinds" width="100%"><br>
      <sub><b>Kite Herald</b> · 绛风鸢</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="images/scene-red-captain.webp" alt="Red Sail Captain on a wind-swept timber crossing" width="100%"><br>
      <sub><b>Red Sail Captain</b> · 红帆长</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-priestess.webp" alt="Astral Priestess under high-altitude starlight" width="100%"><br>
      <sub><b>Astral Priestess</b> · 司曜巫女</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="images/scene-red-pennant.webp" alt="Red pennant course across a ridge" width="100%"><br>
      <sub><b>Red Pennant Run</b> · 悬旗风脊</sub>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td align="center" width="50%">
      <img src="images/star-vault-lynx.webp" alt="Facing first lockkeeper Lan Zhao in Starfrost Vault without a boss HUD" width="100%"><br>
      <sub><b>First Lock · Lan Zhao</b> · Zero-HUD duel inside Starfrost Vault</sub>
    </td>
    <td align="center" width="50%">
      <img src="images/cirque-pocket-map.webp" alt="Hold-to-peek pocket map in East Cirque" width="100%"><br>
      <sub><b>Pocket Map</b> · Hold <code>Tab</code> to glance at inked slopes without pausing</sub>
    </td>
  </tr>
</table>

<table>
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
