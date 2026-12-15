#!/usr/bin/env python3
"""Generate placeholder pixel art for Little Haven - Phase 1.

Everything here is simple, original placeholder artwork drawn procedurally with
Pillow so the project has a small, consistent palette and reproducible assets.
It is NOT final-quality art and is meant to be replaced later.

Usage:
    python tools/generate_placeholder_art.py

Outputs (relative to the project root):
    assets/tilesets/greenfield_tileset.png
    assets/art/characters/player/player_sheet.png
    assets/art/characters/player/player_frames.tres
    assets/art/environment/... (trees, rocks, plants, house, shadow)
"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")

# --- Shared palette -------------------------------------------------------
GRASS = (111, 174, 85)
GRASS_D = (95, 154, 72)
GRASS_L = (133, 196, 105)

DIRT = (185, 138, 90)
DIRT_D = (163, 118, 74)
DIRT_L = (201, 154, 104)

WATER = (79, 159, 214)
WATER_D = (60, 132, 186)
WATER_L = (143, 211, 232)

SHORE = (217, 193, 139)
SHORE_D = (196, 170, 116)

STONE = (142, 142, 150)
STONE_D = (104, 104, 112)
STONE_L = (176, 176, 184)

LEAF_D = (47, 94, 68)
LEAF = (63, 122, 68)
LEAF_L = (78, 145, 80)
LEAF_H = (99, 168, 96)

TRUNK = (107, 74, 47)
TRUNK_D = (86, 58, 36)
TRUNK_L = (128, 92, 58)

ROOF = (201, 111, 74)
ROOF_D = (168, 86, 53)
ROOF_L = (219, 137, 99)

WALL = (232, 211, 169)
WALL_D = (206, 183, 141)
TIMBER = (107, 74, 47)

GLASS = (143, 211, 232)
GLASS_D = (111, 180, 206)

FLOWER_WHITE = (242, 240, 214)
FLOWER_PINK = (233, 150, 160)
FLOWER_YELLOW = (242, 208, 107)

BERRY = (196, 62, 78)
BERRY_L = (232, 108, 112)

MUSHROOM_CAP = (198, 82, 74)
MUSHROOM_CAP_L = (232, 128, 104)
MUSHROOM_STEM = (232, 220, 190)
MUSHROOM_D = (150, 56, 54)


def out_path(rel: str) -> str:
    return os.path.join(ASSETS, rel.replace("/", os.sep))


def save(img: Image.Image, rel: str) -> None:
    path = out_path(rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print(f"wrote {os.path.relpath(path, ROOT)}")


def dot(img: Image.Image, x: int, y: int, color) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), color + (255,) if len(color) == 3 else color)


def pebble(img: Image.Image, x: int, y: int, color) -> None:
    dot(img, x, y, color)
    dot(img, x + 1, y, color)
    dot(img, x, y + 1, color)


# --- Terrain tiles (16x16) -------------------------------------------------
def grass_tile(variant: int) -> Image.Image:
    img = Image.new("RGBA", (16, 16), GRASS + (255,))
    rng = random.Random(100 + variant)
    for _ in range(14):
        dot(img, rng.randrange(16), rng.randrange(16), rng.choice((GRASS_D, GRASS_L)))
    if variant == 2:
        for bx, by in ((3, 9), (11, 4)):
            for i in range(3):
                dot(img, bx, by + i, GRASS_D)
            dot(img, bx, by + 3, GRASS_L)
    if variant == 3:
        for bx, by in ((4, 4), (11, 11)):
            dot(img, bx, by, GRASS_L)
            dot(img, bx + 1, by, GRASS_D)
            dot(img, bx, by + 1, GRASS_D)
    return img


def dirt_tile(variant: int) -> Image.Image:
    img = Image.new("RGBA", (16, 16), DIRT + (255,))
    rng = random.Random(200 + variant)
    for _ in range(18):
        dot(img, rng.randrange(16), rng.randrange(16), rng.choice((DIRT_D, DIRT_L)))
    if variant % 2 == 0:
        pebble(img, rng.randrange(3, 12), rng.randrange(3, 12), DIRT_D)
    return img


def water_tile(variant: int) -> Image.Image:
    img = Image.new("RGBA", (16, 16), WATER + (255,))
    for x in range(16):
        y = 4 + (0 if (x // 3 + variant) % 2 == 0 else 1)
        dot(img, x, y, WATER_L)
        y2 = 11 + (0 if (x // 4 + variant) % 2 == 0 else 1)
        dot(img, x, y2, WATER_D)
    dot(img, (3 + variant * 3) % 13, 2, WATER_L)
    dot(img, 9 - (variant * 2) % 4, 8, WATER_L)
    return img


def shore_tile(variant: int) -> Image.Image:
    img = Image.new("RGBA", (16, 16), SHORE + (255,))
    rng = random.Random(300 + variant)
    for _ in range(16):
        dot(img, rng.randrange(16), rng.randrange(16), rng.choice((SHORE_D, DIRT_L)))
    for _ in range(2):
        pebble(img, rng.randrange(2, 13), rng.randrange(2, 13), STONE_D)
    return img


def build_tileset() -> None:
    sheet = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    rows = (grass_tile, dirt_tile, water_tile, shore_tile)
    for row, factory in enumerate(rows):
        for variant in range(4):
            sheet.paste(factory(variant), (variant * 16, row * 16))
    save(sheet, "tilesets/greenfield_tileset.png")


# --- Player ---------------------------------------------------------------
PALETTE = {
    ".": None,
    "T": (227, 194, 122),   # straw hat
    "t": (201, 164, 92),    # straw hat shade
    "H": (107, 74, 47),     # hair
    "h": (138, 97, 62),     # hair highlight
    "S": (242, 201, 160),   # skin
    "s": (217, 168, 128),   # skin shade
    "E": (43, 43, 51),      # eyes
    "W": (239, 227, 200),   # shirt
    "B": (92, 140, 201),    # sleeves
    "b": (63, 111, 168),    # overall straps
    "P": (56, 75, 107),     # trousers
    "O": (74, 50, 38),      # boots
}

PLAYER_DOWN = [
    "................",
    "......TTTT......",
    ".....TTTTTT.....",
    "....TTTTTTTT....",
    "..tttttttttttt..",
    ".tttttttttttttt.",
    "...HHHHHHHHHH...",
    "..HHSSSSSSSSHH..",
    "..HSSSSSSSSSSH..",
    "..HSSESSSSESSH..",
    "..HSSSSSSSSSSH..",
    "..HSSSSssSSSSH..",
    "...SSSSSSSSSS...",
    "....SSSSSSSS....",
    "..BBWWWWWWWWBB..",
    "..BBWWWbbWWWBB..",
    "..BBWWWbbWWWBB..",
    "...SWWWWWWWWS...",
    "....PPPPPPPP....",
    "....PPPPPPPP....",
    "....PP....PP....",
    "....PP....PP....",
    "...OOO....OOO...",
    "...OOO....OOO...",
]

PLAYER_UP = [
    "................",
    "......TTTT......",
    ".....TTTTTT.....",
    "....TTTTTTTT....",
    "..tttttttttttt..",
    ".tttttttttttttt.",
    "...HHHHHHHHHH...",
    "..HHHHHHHHHHHH..",
    "..HHHHHHHHHHHH..",
    "..HhHHHHHHHHhH..",
    "..HHHHHHHHHHHH..",
    "..HHHHHHHHHHHH..",
    "...HHHHHHHHHH...",
    "....SSSSSSSS....",
    "..BBWWWWWWWWBB..",
    "..BBWWWbbWWWBB..",
    "..BBWWWbbWWWBB..",
    "...SWWWWWWWWS...",
    "....PPPPPPPP....",
    "....PPPPPPPP....",
    "....PP....PP....",
    "....PP....PP....",
    "...OOO....OOO...",
    "...OOO....OOO...",
]

PLAYER_LEFT = [
    "................",
    "......TTTT......",
    ".....TTTTTT.....",
    "....TTTTTTTT....",
    "...tttttttttttt.",
    "..ttttttttttttt.",
    "....HHHHHHHH....",
    "....HSSSSSHHHH..",
    "....HSSSSSHHHH..",
    "....HSSESSHHHH..",
    "....HSSSSSHHHH..",
    "....HSSSSSSHHH..",
    ".....SSSSSSHH...",
    ".....SSSSSS.....",
    "....BWWWWWWW....",
    "....BWWWWWWW....",
    "....BWWWWWWW....",
    "....SWWWWWWW....",
    ".....PPPPPP.....",
    ".....PPPPPP.....",
    ".....PP..PP.....",
    ".....PP..PP.....",
    "....OOO..OOO....",
    "....OOO..OOO....",
]

LEG_STAND = {
    20: "....PP....PP....",
    21: "....PP....PP....",
    22: "...OOO....OOO...",
    23: "...OOO....OOO...",
}
LEG_STRIDE_A = {
    20: "...PP.....PP....",
    21: "...PP.....PP....",
    22: "..OOO.....OOO...",
    23: "..OOO.....OOO...",
}
LEG_STRIDE_B = {
    20: ".....PP....PP...",
    21: ".....PP....PP...",
    22: "....OOO....OOO..",
    23: "....OOO....OOO..",
}
SIDE_LEG_STAND = {
    20: ".....PP..PP.....",
    21: ".....PP..PP.....",
    22: "....OOO..OOO....",
    23: "....OOO..OOO....",
}
SIDE_LEG_A = {
    20: "....PP...PP.....",
    21: "....PP...PP.....",
    22: "...OOO...OOO....",
    23: "...OOO...OOO....",
}
SIDE_LEG_B = {
    20: ".....PP...PP....",
    21: ".....PP...PP....",
    22: "....OOO...OOO...",
    23: "....OOO...OOO...",
}

LEG_SETS = {
    "down": (LEG_STAND, LEG_STRIDE_A, LEG_STRIDE_B),
    "up": (LEG_STAND, LEG_STRIDE_A, LEG_STRIDE_B),
    "left": (SIDE_LEG_STAND, SIDE_LEG_A, SIDE_LEG_B),
}


def _validate_map(rows: list[str], label: str) -> None:
    assert len(rows) == 24, f"{label}: expected 24 rows, got {len(rows)}"
    for index, row in enumerate(rows):
        assert len(row) == 16, f"{label}: row {index} has {len(row)} chars"


def _draw_map(rows: list[str]) -> Image.Image:
    img = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, char in enumerate(row):
            color = PALETTE[char]
            if color is not None:
                img.putpixel((x, y), color + (255,))
    return img


def _shift_up(img: Image.Image, pixels: int = 1) -> Image.Image:
    shifted = Image.new("RGBA", img.size, (0, 0, 0, 0))
    shifted.paste(img, (0, -pixels))
    return shifted


def _player_frame(direction: str, legs: dict[int, str] | None, shift: int = 0) -> Image.Image:
    source = {"down": PLAYER_DOWN, "up": PLAYER_UP, "left": PLAYER_LEFT, "right": PLAYER_LEFT}[direction]
    rows = list(source)
    if legs is not None:
        for index, row in legs.items():
            rows[index] = row
    img = _draw_map(rows)
    if shift:
        img = _shift_up(img, shift)
    if direction == "right":
        img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return img


def build_player() -> None:
    directions = ("down", "up", "left", "right")
    frames: dict[str, list[Image.Image]] = {}
    for direction in directions:
        stand, stride_a, stride_b = LEG_SETS["left" if direction == "right" else direction]
        frames[direction] = [
            _player_frame(direction, None),           # idle 0
            _player_frame(direction, None, shift=1),  # idle 1 (breathing bob)
            _player_frame(direction, stride_a),       # walk 0
            _player_frame(direction, stand),          # walk 1
            _player_frame(direction, stride_b),       # walk 2
            _player_frame(direction, stand),          # walk 3
        ]

    sheet = Image.new("RGBA", (16 * 6, 24 * 4), (0, 0, 0, 0))
    for row, direction in enumerate(directions):
        for col, frame in enumerate(frames[direction]):
            sheet.paste(frame, (col * 16, row * 24))
    save(sheet, "art/characters/player/player_sheet.png")

    lines: list[str] = ['[gd_resource type="SpriteFrames" load_steps=26 format=3]', ""]
    lines.append('[ext_resource type="Texture2D" path="res://assets/art/characters/player/player_sheet.png" id="1"]')
    lines.append("")
    for row, direction in enumerate(directions):
        for col in range(6):
            lines.append(f'[sub_resource type="AtlasTexture" id="AtlasTexture_{direction}_{col}"]')
            lines.append('atlas = ExtResource("1")')
            lines.append(f"region = Rect2({col * 16}, {row * 24}, 16, 24)")
            lines.append("")

    animations = []
    for direction in directions:
        animations.append((f"idle_{direction}", direction, (0, 1), 2.0))
        animations.append((f"walk_{direction}", direction, (2, 3, 4, 5), 8.0))

    parts = ["[resource]", "animations = ["]
    for index, (name, direction, cols, speed) in enumerate(animations):
        frame_entries = []
        for col in cols:
            frame_entries.append(
                '{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%s_%d")\n}' % (direction, col)
            )
        block = '{\n"frames": [\n%s\n],\n"loop": true,\n"name": &"%s",\n"speed": %.1f\n}' % (
            ", ".join(frame_entries),
            name,
            speed,
        )
        parts.append(block + ("," if index < len(animations) - 1 else ""))
    parts.append("]")
    lines.append("\n".join(parts))

    frames_path = out_path("art/characters/player/player_frames.tres")
    os.makedirs(os.path.dirname(frames_path), exist_ok=True)
    with open(frames_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")
    print(f"wrote {os.path.relpath(frames_path, ROOT)}")


# --- Environment props ----------------------------------------------------
def tree_oak() -> Image.Image:
    img = Image.new("RGBA", (48, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([21, 44, 26, 63], fill=TRUNK)
    d.rectangle([25, 46, 26, 63], fill=TRUNK_D)
    d.rectangle([21, 44, 21, 63], fill=TRUNK_L)
    d.rectangle([18, 60, 21, 63], fill=TRUNK_D)
    d.rectangle([26, 60, 29, 63], fill=TRUNK_D)

    d.ellipse([3, 12, 44, 49], fill=LEAF_D)
    d.ellipse([6, 9, 42, 45], fill=LEAF)
    d.ellipse([9, 22, 39, 47], fill=LEAF)
    d.ellipse([12, 5, 35, 29], fill=LEAF_L)
    d.ellipse([25, 15, 43, 37], fill=LEAF_L)
    for hx, hy in ((17, 12), (19, 13), (21, 12), (23, 14), (18, 15), (30, 20), (32, 22)):
        d.point((hx, hy), fill=LEAF_H)

    rng = random.Random(7)
    for _ in range(42):
        x, y = rng.randrange(6, 42), rng.randrange(10, 46)
        if img.getpixel((x, y))[3] > 0:
            img.putpixel((x, y), rng.choice((LEAF_L, LEAF_H, LEAF_D)))
    return img


def tree_pine() -> Image.Image:
    img = Image.new("RGBA", (40, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([18, 50, 22, 63], fill=TRUNK)
    d.rectangle([21, 52, 22, 63], fill=TRUNK_D)
    middle = (48, 102, 74)
    light = (62, 120, 88)
    layers = [
        ([(20, 3), (7, 25), (33, 25)], 2),
        ([(20, 15), (3, 42), (37, 42)], 4),
        ([(20, 30), (1, 57), (39, 57)], 6),
    ]
    for points, inset in layers:
        d.polygon(points, fill=LEAF_D)
        inner = [(x + (inset if x < 20 else -inset), y + 2) for x, y in points]
        inner[0] = (20, points[0][1] + 1)
        d.polygon(inner, fill=middle)
        accent = [(x + (inset + 3 if x < 20 else -(inset + 3)), y + 5) for x, y in points]
        accent[0] = (20, points[0][1] + 3)
        d.polygon(accent, fill=light)
    return img


def rock_large() -> Image.Image:
    img = Image.new("RGBA", (24, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(3, 18), (2, 11), (6, 5), (13, 2), (20, 6), (22, 12), (21, 18)], fill=STONE_D)
    d.polygon([(4, 17), (4, 12), (7, 7), (13, 4), (18, 7), (20, 12), (19, 17)], fill=STONE)
    d.polygon([(7, 8), (12, 5), (17, 8), (14, 10), (9, 10)], fill=STONE_L)
    d.point((5, 14), fill=STONE_L)
    d.point((18, 15), fill=STONE_D)
    for x, y in ((6, 16), (7, 16), (8, 15), (9, 15)):
        img.putpixel((x, y), LEAF_L)
    return img


def rock_small() -> Image.Image:
    img = Image.new("RGBA", (12, 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(1, 9), (1, 5), (4, 2), (8, 1), (11, 4), (11, 9)], fill=STONE_D)
    d.polygon([(2, 8), (2, 5), (5, 3), (8, 2), (10, 5), (10, 8)], fill=STONE)
    d.point((4, 5), fill=STONE_L)
    d.point((7, 6), fill=STONE_L)
    return img


def bush() -> Image.Image:
    img = Image.new("RGBA", (20, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([0, 3, 20, 14], fill=LEAF_D)
    d.ellipse([1, 1, 12, 12], fill=LEAF)
    d.ellipse([8, 0, 19, 11], fill=LEAF)
    d.ellipse([3, 1, 9, 7], fill=LEAF_L)
    d.ellipse([11, 2, 16, 7], fill=LEAF_L)
    for x, y in ((4, 5), (12, 4), (7, 7), (15, 6)):
        img.putpixel((x, y), LEAF_H)
    return img


def berry_bush() -> Image.Image:
    """The Phase 1 bush silhouette with a few berries added."""
    img = bush()
    for x, y in ((4, 6), (12, 5), (7, 9), (15, 8), (9, 4)):
        img.putpixel((x, y), BERRY)
        img.putpixel((x, y - 1), BERRY_L)
    return img


def mushroom_patch() -> Image.Image:
    img = Image.new("RGBA", (18, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Grass tufts around the patch.
    for x, y in ((1, 10), (2, 10), (15, 10), (16, 10)):
        d.point((x, y), fill=LEAF_D)

    # Stems.
    d.rectangle([4, 6, 6, 11], fill=MUSHROOM_STEM)
    d.rectangle([11, 7, 13, 11], fill=MUSHROOM_STEM)
    d.point((4, 11), fill=(206, 192, 160))
    d.point((11, 11), fill=(206, 192, 160))

    # Caps.
    d.ellipse([1, 3, 9, 9], fill=MUSHROOM_CAP)
    d.ellipse([2, 4, 8, 8], fill=MUSHROOM_CAP_L)
    d.ellipse([8, 4, 16, 10], fill=MUSHROOM_CAP)
    d.ellipse([9, 5, 15, 9], fill=MUSHROOM_CAP_L)
    d.line([1, 8, 9, 8], fill=MUSHROOM_D)
    d.line([8, 9, 16, 9], fill=MUSHROOM_D)

    # White spots.
    for x, y in ((4, 5), (6, 6), (11, 6), (13, 7)):
        d.point((x, y), fill=FLOWER_WHITE)
    return img


def icon_wood() -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 5, 12, 10], fill=TRUNK)
    d.rectangle([2, 5, 12, 6], fill=TRUNK_L)
    d.rectangle([2, 9, 12, 10], fill=TRUNK_D)
    d.ellipse([10, 3, 15, 11], fill=TRUNK_L)
    d.ellipse([11, 4, 14, 10], fill=TRUNK)
    d.ellipse([12, 6, 13, 9], fill=TRUNK_D)
    return img


def icon_stone() -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(2, 13), (1, 8), (5, 3), (11, 2), (14, 6), (15, 12), (11, 14), (5, 14)], fill=STONE_D)
    d.polygon([(3, 12), (3, 9), (6, 5), (11, 4), (13, 7), (13, 12), (10, 13), (6, 13)], fill=STONE)
    d.polygon([(6, 6), (10, 4), (12, 7), (9, 9), (6, 8)], fill=STONE_L)
    d.point((5, 11), fill=STONE_L)
    return img


def icon_berries() -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([2, 2, 7, 6], fill=LEAF)
    d.ellipse([9, 2, 14, 6], fill=LEAF_L)
    for cx, cy in ((5, 9), (9, 10), (12, 8), (7, 12)):
        d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=BERRY)
        d.point((cx - 1, cy - 1), fill=BERRY_L)
    return img


def icon_mushrooms() -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([6, 8, 9, 14], fill=MUSHROOM_STEM)
    d.ellipse([2, 3, 13, 10], fill=MUSHROOM_CAP)
    d.ellipse([3, 4, 12, 9], fill=MUSHROOM_CAP_L)
    for x, y in ((5, 5), (8, 6), (10, 4)):
        d.point((x, y), fill=FLOWER_WHITE)
    d.line([2, 9, 13, 9], fill=MUSHROOM_D)
    return img



def flowers() -> Image.Image:
    img = Image.new("RGBA", (16, 12), (0, 0, 0, 0))
    stems = [(3, 4, 10), (8, 5, 11), (12, 3, 10)]
    for x, top, bottom in stems:
        for y in range(top + 2, min(bottom, 11) + 1):
            img.putpixel((x, y), LEAF_D)
        img.putpixel((x - 1, min(bottom, 11) - 2), LEAF)
        img.putpixel((x + 1, min(bottom, 11) - 3), LEAF)

    def bloom(cx: int, cy: int, color) -> None:
        img.putpixel((cx, cy), FLOWER_YELLOW)
        img.putpixel((cx - 1, cy), color)
        img.putpixel((cx + 1, cy), color)
        img.putpixel((cx, cy - 1), color)
        img.putpixel((cx, cy + 1), color)

    bloom(3, 4, FLOWER_WHITE)
    bloom(8, 5, FLOWER_PINK)
    bloom(12, 3, FLOWER_WHITE)
    return img


def farmhouse() -> Image.Image:
    img = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Stone foundation
    d.rectangle([6, 72, 74, 79], fill=STONE)
    d.rectangle([6, 72, 74, 73], fill=STONE_L)
    for x in range(8, 74, 7):
        d.line([x, 74, x, 79], fill=STONE_D)
    d.line([6, 76, 74, 76], fill=STONE_D)

    # Walls and timber frame
    d.rectangle([8, 33, 72, 73], fill=WALL)
    d.rectangle([8, 66, 72, 73], fill=WALL_D)
    d.rectangle([8, 33, 11, 73], fill=TIMBER)
    d.rectangle([69, 33, 72, 73], fill=TIMBER)
    d.rectangle([8, 33, 72, 35], fill=TIMBER)

    # Roof (drawn over the wall top)
    d.polygon([(0, 38), (40, 2), (80, 38)], fill=ROOF_D)
    d.polygon([(4, 37), (40, 6), (76, 37)], fill=ROOF)
    d.line([7, 34, 40, 9], fill=ROOF_L)
    d.line([73, 34, 40, 9], fill=ROOF_D)
    for y in (16, 24, 32):
        d.line([8 + (y - 6), y, 72 - (y - 6), y], fill=ROOF_D)

    # Chimney
    d.rectangle([55, 6, 64, 26], fill=(176, 96, 90))
    d.rectangle([55, 6, 64, 8], fill=(120, 62, 58))
    d.rectangle([53, 4, 66, 8], fill=(140, 74, 68))

    # Door
    d.rectangle([33, 52, 47, 73], fill=TIMBER)
    d.rectangle([35, 54, 45, 73], fill=(107, 74, 47))
    d.rectangle([36, 56, 44, 71], fill=(128, 92, 58))
    d.rectangle([41, 63, 43, 65], fill=(230, 196, 112))

    # Windows
    for left in (13, 51):
        d.rectangle([left, 43, left + 15, 58], fill=TIMBER)
        d.rectangle([left + 2, 45, left + 13, 56], fill=GLASS)
        d.rectangle([left + 2, 45, left + 13, 46], fill=GLASS_D)
        d.line([left + 7, 45, left + 7, 56], fill=TIMBER)
        d.line([left + 2, 50, left + 13, 50], fill=TIMBER)
        # Flower box
        d.rectangle([left, 58, left + 15, 61], fill=(128, 92, 58))
        for x in (left + 2, left + 6, left + 10, left + 13):
            d.point((x, 57), fill=FLOWER_PINK)
            d.point((x + 1, 57), fill=FLOWER_WHITE)

    # Front step
    d.rectangle([31, 73, 49, 77], fill=STONE_L)
    d.rectangle([31, 77, 49, 79], fill=STONE_D)
    return img


def shadow() -> Image.Image:
    img = Image.new("RGBA", (20, 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([1, 1, 18, 6], fill=(20, 26, 24, 70))
    return img


def build_environment() -> None:
    save(tree_oak(), "art/environment/trees/tree_oak.png")
    save(tree_pine(), "art/environment/trees/tree_pine.png")
    save(rock_large(), "art/environment/rocks/rock_large.png")
    save(rock_small(), "art/environment/rocks/rock_small.png")
    save(bush(), "art/environment/plants/bush.png")
    save(berry_bush(), "art/environment/plants/berry_bush.png")
    save(mushroom_patch(), "art/environment/plants/mushroom_patch.png")
    save(flowers(), "art/environment/plants/flowers.png")
    save(farmhouse(), "art/environment/buildings/farmhouse.png")
    save(shadow(), "art/environment/misc/shadow.png")


def build_ui() -> None:
    save(icon_wood(), "art/ui/icons/icon_wood.png")
    save(icon_stone(), "art/ui/icons/icon_stone.png")
    save(icon_berries(), "art/ui/icons/icon_berries.png")
    save(icon_mushrooms(), "art/ui/icons/icon_mushrooms.png")


def main() -> None:
    _validate_map(PLAYER_DOWN, "down")
    _validate_map(PLAYER_UP, "up")
    _validate_map(PLAYER_LEFT, "left")
    build_tileset()
    build_player()
    build_environment()
    build_ui()
    print("placeholder art generated")


if __name__ == "__main__":
    main()
