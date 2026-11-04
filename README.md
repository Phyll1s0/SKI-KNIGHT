<div align="center">

# SKI KNIGHT

**Find your line through a frozen mountain.**

A 2D skiing action-exploration adventure, built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/Status-In%20Development-D7A23B" alt="In development">
</p>

<p>
  <a href="#gameplay">Gameplay</a> &middot;
  <a href="#the-mountain">The Mountain</a> &middot;
  <a href="#screenshots">Screenshots</a> &middot;
  <a href="#run">Play Locally</a>
</p>

<img src="docs/blog/images/mountain-at-dawn.png" alt="SKI KNIGHT mountain environment artwork at dawn" width="100%">

<sub>Project environment artwork. In-engine screenshots below.</sub>

</div>

Take up a sword, step onto your skis, and follow the old routes into the snow. **SKI KNIGHT** follows a young knight across an interconnected mountain, through frozen passages and guarded chambers, toward the history behind four mountain locks.

**Five regions. Four main bosses. Nine Snow Oath emblems.** A journey shaped by momentum, discovery, and the paths you open along the way.

> **Development build:** The game is playable and still evolving. Movement, animation, terrain, and balance are being refined. The current in-game interface is Chinese.

## Gameplay

- **Turn momentum into an opening.** Build speed downhill, brake for precise landings, and carry Snowflow into stronger melee attacks. Reversal assistance, buffered actions, and forgiving jump timing help keep movement responsive.
- **Learn the mountain.** Discover named rooms, remember landmarks, and return with new abilities. Rest nodes, cable cars, hidden passages, and looping shortcuts connect the climb.
- **Read the fight.** Recognize enemy windups, dodge active attacks, and answer during recovery. Four main bosses guard enclosed arenas, with attacks and positioning that change through the encounter.
- **Shape your loadout.** Equip Snow Oath emblems for movement control, melee combat, or exploration. Combine them with equipment upgrades, skills, and supplies from mountain shops.
- **Follow the traces left behind.** Find notes and records, revisit them in the story log, and continue the journey beyond the final confrontation.

## The Mountain

| Region | Along the Route |
| --- | --- |
| **Snow Entrance** | Open slopes, training challenges, early encounters, and the first shelters. |
| **Glacier Maze** | Slippery ice, branching high and low paths, crystals, and locked archives. |
| **Blizzard Highlands** | Strong winds, exposed crossings, and sheltered places to recover. |
| **Ice Cave** | Blue-lit interiors, restricted visibility, hidden records, and underground routes. |
| **Snowy Peak** | The final ascent, guardian chambers, and a path beyond the summit battle. |

## Screenshots

| Snow Entrance | Ice Cave |
| :---: | :---: |
| ![The knight on a snowy platform in the entrance area](docs/blog/images/snow-entrance.png) | ![The knight exploring a blue-lit underground room with limited visibility](docs/blog/images/ice-cave.png) |
| First steps on the mountain. | A different pace beneath the ice. |

### A Map That Grows With the Journey

Discover room outlines, track exits, and find rest points and shops. Nearby markers are clustered or spaced apart to keep busy areas readable.

![Glacier Maze regional map with room connections and services](docs/blog/images/region-map.png)

*Development screenshot with room discovery expanded for demonstration. During normal play, rooms are revealed through exploration.*

<details>
<summary><strong>Character Action Artwork</strong></summary>

![The heroine's standing, skiing, braking, jumping, and combat poses](docs/blog/images/heroine-actions.png)

*Action reference artwork, not a gameplay screenshot. The project uses AI-generated artwork alongside in-engine visuals, with regional terrain, foregrounds, effects, and character animation timelines.*

</details>

## Run

**Requires Godot 4.6 or newer.**

1. Clone or download this repository.
2. Open `game/project.godot` in the Godot editor and let the assets import.
3. Press **F5** to start from the main menu.

With Godot available in your terminal, run from the repository root:

```bash
godot --editor --path game
```

After the initial asset import, you can launch the game directly:

```bash
godot --path game
```

## Controls

| Action | Default Key |
| --- | --- |
| Move | `A` / `D` |
| Jump | `Space` |
| Brake | `S` |
| Attack | `J` |
| Use an unlocked skill | `K` |
| Interact | `F` |
| Regional map | `M` |
| Story log | `N` |
| Toggle minimap | `Tab` |
| Zoom map | `+` / `-` |
| Pause | `Esc` |

Keyboard bindings can be changed in settings. Gamepad input is also supported.

<details>
<summary><strong>Development and Repository Notes</strong></summary>

- The Godot project lives in [`game/`](game/); scenes, scripts, runtime artwork, audio, and fonts live alongside it.
- Development builds include verification scenes under `game/tests/`. Local playtest telemetry can record deaths, navigation stalls, purchases, levels, and boss timing as JSON/CSV.
- Runtime assets and Godot `.import` sidecar files belong with the project. Generated caches and exported builds are ignored through `.gitignore`.
- Private design, balance, story, requirement, and progress documents stay local.

</details>

---

## Read More

For a closer look at the movement, exploration, artwork, and ideas behind the game:

**[Read the SKI KNIGHT article on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
