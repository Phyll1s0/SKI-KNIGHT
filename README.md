<div align="center">

# SKI KNIGHT

**One mountain. Four locks. A sword and a pair of skis.**

A 2D skiing action-exploration adventure, built in Godot 4.

<p>
  <img src="https://img.shields.io/badge/Godot-4.6%2B-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.6 or newer">
  <img src="https://img.shields.io/badge/Language-GDScript-5B9B56" alt="Written in GDScript">
  <img src="https://img.shields.io/badge/Status-In%20Development-D7A23B" alt="In development">
</p>

<p>
  <a href="#run">Play locally</a> &middot;
  <a href="#gameplay">Gameplay</a> &middot;
  <a href="#the-mountain">The Mountain</a> &middot;
  <a href="#screenshots">Screenshots</a> &middot;
  <a href="#controls">Controls</a>
</p>

<img src="docs/blog/images/mountain-at-dawn.png" alt="SKI KNIGHT mountain environment artwork at dawn" width="100%">

<sub>Project environment artwork. In-engine screenshots below.</sub>

</div>

Under the glacier, a freight bucket still runs between two abandoned loading docks. Ride it to the old press and you can take an impression of the handprint left in its die. Miss it and the lower cast beds offer another way through.

**SKI KNIGHT** follows a young knight tracing the history of four mountain locks. Across five regions, the same slope can be a route in, a shortcut home, or the run-up to a sword strike.

**First run:** Open [the Godot project](game/project.godot) in Godot 4.6+ and press **F5**. The playable development build has a Chinese interface. [Setup instructions below.](#run)

## Gameplay

- **Turn momentum into an opening.** Build speed downhill, brake for precise landings, and carry Snowflow into stronger melee attacks. Reversal assistance, buffered actions, and forgiving jump timing help keep movement responsive.
- **Learn the mountain.** Discover named rooms, remember landmarks, and return with new abilities. Rest nodes, cable cars, hidden passages, and looping shortcuts connect the climb.
- **Read the fight.** A reel cart commits to a straight charge; a caliper is dangerous at the tips of its jaws. A pellet grazes without locking the controls. A heavy blow knocks the knight back, but the brake still works. The brief frost tint means you can move again before another hit can hurt you.
- **Shape your loadout.** Equip Snow Oath emblems for movement control, melee combat, or exploration. Combine them with equipment upgrades, skills, and supplies from mountain shops.
- **Follow the traces left behind.** Find notes and records, revisit them in the story log, and continue the journey beyond the final confrontation.

## The Mountain

| Region | Along the Route |
| --- | --- |
| **Snow Entrance** | Open slopes, training challenges, early encounters, and the first shelters. |
| **Glacier Maze** | Lower the weighbridge, cross the eastern cirque, or return along the sheltered valley. |
| **Blizzard Highlands** | Strong winds, exposed crossings, and sheltered places to recover. |
| **Ice Cave** | Beyond the winch house, take the foundry floor or ride the bucket to the stamping gallery. The giant still guards the summit gate. |
| **Snowy Peak** | Face the Snow King. On the return descent, jump the gap in the flag walk or drop into the wind valley below. |

**Behind the trail:** Look for a recessed arch beside the rescue bell and press **F** on the ground. Each region has a second passage behind its rescue hall, with a low route back to the loft and an optional upper keepsake. The kiln's drying ramp is gentle; the iceworks has a slanted lift, and the listening shaft asks for two successive climbs.

**Across the divide:** At the training mountain's mail viaduct, look for a brass sign with two peaks and press **F**. The old pack road runs past the glacier camp and beneath the highlands. Follow the sheltered valley without jumping, or climb the broken viaduct for a surveyor's note. Beyond the second lock, cross the saddle to the north face: ride the freight lift to the cornice or follow the moraine toward the cave and summit. Each home station must first be opened from its own region; on the return trip it brings you back to that very spot.

![The knight at the broken pack-road viaduct above the lower snow route](docs/blog/images/divide-viaduct.webp)

## Screenshots

| Eastern Cirque | The Third Lock |
| :---: | :---: |
| ![The knight at a shelter, with her dark pocket map unfolded](docs/blog/images/cirque-pocket-map.webp) | ![The knight and the chain-wielding giant on the Ice Cave arena floor](docs/blog/images/third-lock-arena.webp) |
| The pocket map is optional. | The arena with the map stowed. |

### A Map That Grows With the Journey

The pocket map only appears while you **hold Tab** (hold the right stick button on a controller). Release to clear the screen. The coral arrow is you, mint lines are the current route, and gold dashes mark cable travel. Press **M** for the larger regional atlas without unfolding the pocket map.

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
| Glance at the pocket map | Hold `Tab` |
| Zoom map | `+` / `-` |
| Pause | `Esc` |

Keyboard bindings can be changed in settings. Gamepad input is also supported.

<details>
<summary><strong>Development and Repository Notes</strong></summary>

- The Godot project lives in [`game/`](game/); scenes, scripts, runtime artwork, audio, and fonts live alongside it.
- Development builds include verification scenes under `game/tests/`. Local playtest telemetry can record deaths, navigation stalls, purchases, levels, and boss timing as JSON/CSV.
- Runtime assets and Godot `.import` sidecar files belong with the project. Generated caches and exported builds are ignored through `.gitignore`.
- Private design, balance, story, requirement, and progress documents stay local.

From the repository root, run `python3 game/tools/verify_campaign.py` for a clean import and the full gameplay checks. Use `--suite flow` for saves, endings and interactions, or `--suite animation` for movement and combat. The runner uses Git-tracked project files and a fresh, disposable save for each check. Stage new runtime files before testing them.

</details>

---

## Read More

For a closer look at the movement, exploration, artwork, and ideas behind the game:

**[Read the SKI KNIGHT article on phyll1s0.com](https://phyll1s0.com/posts/ski-knight)**
