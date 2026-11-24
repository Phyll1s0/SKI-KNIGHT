#!/usr/bin/env python3
import argparse
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
GENERATED = ROOT / "assets" / "generated"


def fit_image(source: Image.Image, size: tuple[int, int]) -> Image.Image:
    source = source.convert("RGBA")
    scale = min(size[0] / source.width, size[1] / source.height)
    resized = source.resize(
        (max(1, round(source.width * scale)), max(1, round(source.height * scale))),
        Image.Resampling.LANCZOS,
    )
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(
        resized,
        ((size[0] - resized.width) // 2, (size[1] - resized.height) // 2),
    )
    return canvas


def normalize_frame_anchor(frame: Image.Image, bottom_margin: int = 2) -> Image.Image:
    """Align generated poses without changing their relative scale."""
    frame = frame.convert("RGBA")
    visible_alpha = frame.getchannel("A").point(lambda value: 255 if value > 5 else 0)
    alpha_box = visible_alpha.getbbox()
    if alpha_box is None:
        return frame
    left, top, right, bottom = alpha_box
    desired_center_x = frame.width / 2
    content_center_x = (left + right) / 2
    offset_x = round(desired_center_x - content_center_x)
    offset_x = max(-left, min(offset_x, frame.width - right))
    desired_bottom = frame.height - bottom_margin
    offset_y = desired_bottom - bottom
    offset_y = max(-top, min(offset_y, frame.height - bottom))
    canvas = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    canvas.alpha_composite(frame, (offset_x, offset_y))
    return canvas


def grid_to_strip(source_path: Path, output_path: Path, cell_size: tuple[int, int]) -> None:
    source = Image.open(source_path).convert("RGBA")
    frames: list[Image.Image] = []
    for row in range(3):
        for column in range(4):
            left = round(column * source.width / 4)
            right = round((column + 1) * source.width / 4)
            top = round(row * source.height / 3)
            bottom = round((row + 1) * source.height / 3)
            frame = fit_image(source.crop((left, top, right, bottom)), cell_size)
            frames.append(normalize_frame_anchor(frame))
    strip = Image.new("RGBA", (cell_size[0] * len(frames), cell_size[1]), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        strip.alpha_composite(frame, (index * cell_size[0], 0))
    strip.save(output_path, optimize=True)


def split_terrain(source_name: str, output_names: list[str]) -> None:
    source = Image.open(GENERATED / "terrain" / source_name).convert("RGB")
    gutter = max(8, round(source.width * 0.0105))
    half_x = source.width // 2
    half_y = source.height // 2
    boxes = [
        (0, 0, half_x - gutter // 2, half_y - gutter // 2),
        (half_x + gutter // 2, 0, source.width, half_y - gutter // 2),
        (0, half_y + gutter // 2, half_x - gutter // 2, source.height),
        (half_x + gutter // 2, half_y + gutter // 2, source.width, source.height),
    ]
    for box, output_name in zip(boxes, output_names, strict=True):
        source.crop(box).resize((768, 768), Image.Resampling.LANCZOS).save(
            GENERATED / "terrain" / output_name,
            optimize=True,
        )


def split_foregrounds() -> None:
    source = Image.open(
        GENERATED / "foregrounds" / "region_foreground_atlas_transparent.png"
    ).convert("RGBA")
    names = [
        "training_bell_foreground.png",
        "glacier_crystal_foreground.png",
        "blizzard_flag_foreground.png",
        "ice_cave_lantern_foreground.png",
        "summit_crown_foreground.png",
    ]
    for column, output_name in enumerate(names):
        left = round(column * source.width / 5)
        right = round((column + 1) * source.width / 5)
        cell = source.crop((left, 0, right, source.height))
        alpha_box = cell.getchannel("A").getbbox()
        if alpha_box is not None:
            cell = cell.crop(alpha_box)
        fitted = fit_image(cell, (384, 448))
        fitted.save(GENERATED / "foregrounds" / output_name, optimize=True)


def split_effects() -> None:
    source = Image.open(
        GENERATED / "effects" / "gameplay_vfx_atlas_transparent.png"
    ).convert("RGBA")
    names = [
        "ski_spray_effect.png",
        "brake_spray_effect.png",
        "landing_puff_effect.png",
        "ice_slash_effect.png",
        "ice_crack_burst_effect.png",
        "blizzard_streak_effect.png",
        "boss_warning_rune_effect.png",
        "story_chime_motes_effect.png",
    ]
    for index, output_name in enumerate(names):
        row = index // 4
        column = index % 4
        left = round(column * source.width / 4)
        right = round((column + 1) * source.width / 4)
        top = round(row * source.height / 2)
        bottom = round((row + 1) * source.height / 2)
        cell = source.crop((left, top, right, bottom))
        alpha_box = cell.getchannel("A").getbbox()
        if alpha_box is not None:
            cell = cell.crop(alpha_box)
        fit_image(cell, (256, 192)).save(
            GENERATED / "effects" / output_name,
            optimize=True,
        )


def pack_enemy_poses(source_path: Path) -> None:
    """Pack irregular artwork by body pivot, not the extent of a sword or tail."""
    poses = {
        # Crop bounds, followed by the weight-bearing point in source coordinates.
        "snowman_guard": (0.50, [
            (40, 48, 216, 266, 120, 255), (260, 56, 435, 266, 337, 255),
            (484, 57, 646, 266, 558, 255), (700, 56, 948, 266, 771, 255),
            (949, 72, 1245, 282, 1017, 255), (1246, 39, 1490, 280, 1347, 265),
        ]),
        "ice_turret": (0.54, [
            (36, 288, 201, 501, 117, 488), (250, 288, 423, 502, 329, 492),
            (464, 288, 643, 508, 550, 495), (686, 288, 966, 509, 766, 499),
            (1196, 305, 1468, 527, 1326, 515),
        ]),
        "ice_cat": (0.54, [
            (24, 742, 230, 943, 148, 932), (279, 768, 546, 948, 451, 935),
            (593, 784, 902, 949, 779, 939), (934, 723, 1184, 937, 1071, 901),
            (1207, 744, 1428, 949, 1333, 938),
        ]),
    }
    source = Image.open(source_path).convert("RGBA")
    if source.size != (1536, 1024):
        raise ValueError("Enemy art survey expects the original 1536x1024 sheet")
    for name, (scale, frames) in poses.items():
        strip = Image.new("RGBA", (256 * len(frames), 160))
        for index, (left, top, right, bottom, pivot_x, sole_y) in enumerate(frames):
            pose = source.crop((left, top, right, bottom))
            pose = pose.resize((round(pose.width * scale), round(pose.height * scale)), Image.Resampling.LANCZOS)
            x, y = 128 - round((pivot_x - left) * scale), 140 - round((sole_y - top) * scale)
            if min(x, y) < 0 or x + pose.width > 256 or y + pose.height > 160:
                raise ValueError(f"{name} pose {index} crosses the gutter")
            strip.alpha_composite(pose, (256 * index + x, y))
        strip.save(GENERATED / "animation" / f"{name}_poses.png", optimize=True)


def main() -> None:
    animation_dir = GENERATED / "animation"
    grid_to_strip(
        animation_dir / "player_heroine_timeline_4x3_transparent.png",
        animation_dir / "player_heroine_timeline_12x256.png",
        (256, 192),
    )
    grid_to_strip(
        animation_dir / "player_heroine_blonde_timeline_4x3_transparent.png",
        animation_dir / "player_heroine_blonde_timeline_12x256.png",
        (256, 192),
    )
    for stem in [
        "ice_lynx",
        "frozen_guard",
        "avalanche_giant",
        "snow_king",
        "armored_ice_bear",
    ]:
        grid_to_strip(
            animation_dir / f"{stem}_timeline_4x3_transparent.png",
            animation_dir / f"{stem}_timeline_12x320.png",
            (320, 220),
        )
    split_terrain(
        "outdoor_terrain_atlas_v2.png",
        [
            "training_powder_surface.png",
            "glacier_cracked_surface.png",
            "blizzard_hardpack_surface.png",
            "summit_dawn_surface.png",
        ],
    )
    split_terrain(
        "ice_cave_terrain_atlas_v2.png",
        [
            "cave_entry_frost_surface.png",
            "cave_blue_wall_surface.png",
            "cave_dark_labyrinth_surface.png",
            "cave_white_night_core_surface.png",
        ],
    )
    split_foregrounds()
    split_effects()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--enemy-source", type=Path, help="Only repack common enemies from the local transparent source sheet")
    options = parser.parse_args()
    if options.enemy_source:
        pack_enemy_poses(options.enemy_source)
    else:
        main()
