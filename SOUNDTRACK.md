# Soundtrack and audio

[SKI KNIGHT](README.md) · [Controls](CONTROLS.md) · [Mountain](MOUNTAIN.md) · [Development](DEVELOPMENT.md)

## Music on the trail

The game pairs **27 Vorbis tracks and transition cues** with **25 WAV effects**. Preview the Music, Environment and Combat sliders (`音乐 / 环境 / 招式`) in Options.

The mix leaves room for ski edges and bells. Each act has a second arrangement for side trails that shares the downbeat with the main theme. During a duel, the two arrangements crossfade mid-phrase.

| Location / Scene | Exploration & Atmosphere |
| --- | --- |
| Main Menu & Cabin | [Before the First Run](game/assets/sounds/music/main_menu.ogg) — a three-note piano call that follows you up the mountain |
| Homecoming Village, Victory & Hearth | [Hearth](game/assets/sounds/music/hearth.ogg) — solo piano in the warm lower register once you bring the mountain home |
| Northridge Pass | [First Tracks](game/assets/sounds/music/snow_entrance.ogg) · piano and harp in 6/8. On [A Folded Letter](game/assets/sounds/music/snow_entrance_side.ogg), a folk harp answers the rising figure on the way down. |
| Starfrost Glacier | [Sounding Ice](game/assets/sounds/music/glacier_maze.ogg) · a harp call with soft mallets below it. [Under Glass](game/assets/sounds/music/glacier_maze_side.ogg) turns the same crossing into a piano syncopation. |
| Windbreak Ridge | [Lee of the Ridge](game/assets/sounds/music/blizzard.ogg) · a bass recorder takes a breath between phrases. [Loose Sails](game/assets/sounds/music/blizzard_side.ogg) catches the other two beats on plucked strings. |
| Deepwell Ice Cave | [Under the Lamp](game/assets/sounds/music/ice_cave.ogg) · marimba in groups of three and two. A low piano trades places with the wooden bars on [The Counterweight](game/assets/sounds/music/ice_cave_side.ogg). |
| Crown Summit | [Last Ascent](game/assets/sounds/music/snowy_peak.ogg) · the piano climbs in minor. On [The Other Horizon](game/assets/sounds/music/snowy_peak_side.ogg) the harp recalls the cabin theme over the same bass. |

## Encounters

| Encounter | Phase I | Phase II / Rising |
| --- | --- | --- |
| Lan Zhao | [Beneath the Ice](game/assets/sounds/music/starfrost.ogg) — viola leaning a semitone above bass; clipped plucks go silent before the lunge | [Closing Distance](game/assets/sounds/music/starfrost_rise.ogg) — tremolo strings and low toms closing in without accelerating |
| Herzen | [Break the White Lock](game/assets/sounds/music/keepers.ogg) — twin-guitar alpine rocker | [Shieldbreak](game/assets/sounds/music/keepers_rise.ogg) — harmonized lead over double kicks |
| Orma | [Diehammer](game/assets/sounds/music/diehammer.ogg) — five-beat forge pulse lifting and dropping the hammer | [The Second Stroke](game/assets/sounds/music/diehammer_rise.ogg) — muted guitar and metallic cross-accents |
| Snow King | [The Weight of the Crown](game/assets/sounds/music/crownless.ogg) — low D beneath organ, cello, and timpani | [White Reign](game/assets/sounds/music/crownless_rise.ogg) — the same slow tread under distorted guitars, choir, and running strings |
| White Night Echo *(Secret)* | [White Night](game/assets/sounds/music/white_night.ogg) — mirrored storm theme locked to phase transitions | [White Night Rise](game/assets/sounds/music/white_night_rise.ogg) — tempest climax paired with 5 synced cues ([peal](game/assets/sounds/music/white_night_peal.ogg), [inhale](game/assets/sounds/music/white_night_inhale.ogg), [fault](game/assets/sounds/music/white_night_fault.ogg), [facet](game/assets/sounds/music/white_night_facet.ogg), [daybreak coda](game/assets/sounds/music/white_night_daybreak.ogg)) |

## Credits

The menu and exploration cues combine [VCSL](https://github.com/sgossner/VCSL) instruments with synthesized resonance (`render_score.py`, `trail_variations.py`, `trail_atmospheres.py`). Guardian cues use S. Christian Collins' [GeneralUser GS](https://www.schristiancollins.com/generaluser.php) via FluidSynth (`render_feature_music.py`). The WAV effects, from ski edges to the seven sword-contact layers, are generated deterministically by `build_audio_assets.py`.
