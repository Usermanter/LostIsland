#!/usr/bin/env python3
# 生成像素美术资源（角色动画帧 / 瓦片 / 道具 / 图集）
import os, random
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "assets", "sprites")
os.makedirs(OUT, exist_ok=True)
random.seed(20261213)

# ---------- 调色板 ----------
SKIN   = (222, 170, 130, 255)
SKIN_D = (185, 132, 96, 255)
HAIR   = (58, 42, 34, 255)
SHIRT  = (54, 82, 140, 255)
SHIRT_D= (38, 60, 106, 255)
PANTS  = (58, 62, 78, 255)
BOOT   = (36, 32, 30, 255)
METAL  = (176, 182, 190, 255)
METAL_D= (120, 126, 136, 255)
WOOD   = (120, 84, 52, 255)
WOOD_D = (86, 58, 34, 255)
STONE  = (116, 118, 124, 255)
STONE_D= (84, 86, 92, 255)
STONE_L= (146, 148, 154, 255)
DIRT   = (108, 78, 52, 255)
DIRT_D = (78, 54, 34, 255)
GRASS  = (74, 134, 66, 255)
GRASS_D= (52, 104, 48, 255)
GRASS_L= (104, 168, 82, 255)
SAND   = (206, 186, 132, 255)
SAND_D = (172, 150, 104, 255)
WATER  = (58, 122, 168, 210)
WATER_D= (40, 94, 138, 220)
LEAF   = (58, 118, 60, 255)
LEAF_D = (40, 88, 46, 255)
FIRE1  = (250, 210, 96, 255)
FIRE2  = (246, 150, 50, 255)
FIRE3  = (190, 74, 34, 255)
ORANGE = (208, 128, 56, 255)
RED    = (188, 62, 58, 255)
CLEAR  = (0, 0, 0, 0)

def px(d, x, y, c):
    d.point((x, y), fill=c)

def rect(d, x, y, w, h, c):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

# ---------- 角色：16x24，帧序列 ----------
# 0 idle A, 1 idle B, 2..7 walk, 8 jump, 9 fall, 10 swing A, 11 swing B
W, H, FRAMES = 16, 24, 12
player_sheet = Image.new("RGBA", (W * FRAMES, H), CLEAR)

def draw_body(img, leg_phase=0, arm_phase=0, bob=0, swing=0):
    d = ImageDraw.Draw(img)
    y0 = bob
    # 腿
    lx, rx = 5, 9
    if leg_phase == 0:
        rect(d, lx, 18 + y0, 2, 5, PANTS); rect(d, rx, 18 + y0, 2, 5, PANTS)
        rect(d, lx, 22 + y0, 2, 2, BOOT);  rect(d, rx, 22 + y0, 2, 2, BOOT)
    elif leg_phase == 1:  # 前腿抬
        rect(d, lx, 17 + y0, 2, 5, PANTS); rect(d, rx, 18 + y0, 2, 5, PANTS)
        rect(d, lx - 1, 21 + y0, 3, 2, BOOT); rect(d, rx, 22 + y0, 2, 2, BOOT)
    elif leg_phase == 2:  # 跨开
        rect(d, lx - 1, 18 + y0, 2, 5, PANTS); rect(d, rx + 1, 18 + y0, 2, 5, PANTS)
        rect(d, lx - 2, 22 + y0, 3, 2, BOOT); rect(d, rx + 1, 22 + y0, 3, 2, BOOT)
    else:  # 后腿抬
        rect(d, lx, 18 + y0, 2, 5, PANTS); rect(d, rx, 17 + y0, 2, 5, PANTS)
        rect(d, lx, 22 + y0, 2, 2, BOOT);  rect(d, rx - 1, 21 + y0, 3, 2, BOOT)
    # 躯干
    rect(d, 5, 10 + y0, 6, 9, SHIRT)
    rect(d, 5, 10 + y0, 1, 9, SHIRT_D)
    rect(d, 5, 17 + y0, 6, 1, (40, 40, 48, 255))
    # 手臂
    if swing == 0:
        rect(d, 4, 11 + y0 + arm_phase, 2, 5, SHIRT_D); rect(d, 4, 15 + y0 + arm_phase, 2, 2, SKIN)
        rect(d, 10, 11 + y0 - arm_phase, 2, 5, SHIRT_D); rect(d, 10, 15 + y0 - arm_phase, 2, 2, SKIN)
    elif swing == 1:   # 举起（准备砍）
        rect(d, 10, 8 + y0, 2, 5, SHIRT_D); rect(d, 11, 6 + y0, 2, 2, SKIN)
        rect(d, 4, 12 + y0, 2, 5, SHIRT_D); rect(d, 4, 16 + y0, 2, 2, SKIN)
    else:              # 挥下
        rect(d, 12, 12 + y0, 4, 2, SHIRT_D); rect(d, 14, 13 + y0, 2, 2, SKIN)
        rect(d, 4, 12 + y0, 2, 4, SHIRT_D); rect(d, 4, 15 + y0, 2, 2, SKIN)
    # 头
    rect(d, 5, 3 + y0, 6, 7, SKIN)
    rect(d, 5, 3 + y0, 6, 2, HAIR)
    rect(d, 4, 4 + y0, 1, 3, HAIR)
    rect(d, 11, 4 + y0, 1, 3, HAIR)
    px(d, 6, 7 + y0, (30, 30, 36, 255)); px(d, 9, 7 + y0, (30, 30, 36, 255))
    rect(d, 6, 9 + y0, 4, 1, SKIN_D)

poses = [
    dict(leg_phase=0, bob=0, swing=0),
    dict(leg_phase=0, bob=1, swing=0),
    dict(leg_phase=1, bob=0, swing=0),
    dict(leg_phase=2, bob=0, swing=0),
    dict(leg_phase=3, bob=0, swing=0),
    dict(leg_phase=0, bob=0, swing=0),
    dict(leg_phase=1, bob=1, swing=0),
    dict(leg_phase=2, bob=1, swing=0),
    dict(leg_phase=1, bob=0, swing=0),   # jump
    dict(leg_phase=2, bob=0, swing=0),   # fall
    dict(leg_phase=0, bob=0, swing=1),   # swing up
    dict(leg_phase=0, bob=0, swing=2),   # swing down
]
for i, p in enumerate(poses):
    cell = Image.new("RGBA", (W, H), CLEAR)
    draw_body(cell, **p)
    player_sheet.paste(cell, (i * W, 0))
player_sheet.save(os.path.join(OUT, "player.png"))

# ---------- 瓦片图集 16x16 x 12 ----------
T = 16
tiles = ["grass", "dirt", "stone", "sand", "wood", "leaf",
         "water_a", "water_b", "ore_metal", "ore_stone", "cobble", "plant"]
tile_sheet = Image.new("RGBA", (T * len(tiles), T), CLEAR)

def noise_fill(d, base, dark, light, n=26):
    rect(d, 0, 0, T, T, base)
    for _ in range(n):
        x, y = random.randrange(T), random.randrange(T)
        px(d, x, y, dark if random.random() < 0.6 else light)

for i, name in enumerate(tiles):
    cell = Image.new("RGBA", (T, T), CLEAR)
    d = ImageDraw.Draw(cell)
    if name == "grass":
        noise_fill(d, DIRT, DIRT_D, (126, 92, 62, 255))
        rect(d, 0, 0, T, 4, GRASS)
        for x in range(T):
            if random.random() < 0.5: px(d, x, 0, GRASS_L)
        rect(d, 0, 4, T, 1, GRASS_D)
        for _ in range(4):
            x = random.randrange(T); rect(d, x, 1, 1, 2, GRASS_L)
    elif name == "dirt":
        noise_fill(d, DIRT, DIRT_D, (126, 92, 62, 255))
    elif name == "stone":
        noise_fill(d, STONE, STONE_D, STONE_L, 20)
        d.line([2, 6, 8, 10], fill=STONE_D)
    elif name == "sand":
        noise_fill(d, SAND, SAND_D, (222, 206, 158, 255), 30)
    elif name == "wood":
        rect(d, 0, 0, T, T, WOOD)
        for x in range(0, T, 4): rect(d, x, 0, 1, T, WOOD_D)
        rect(d, 0, 0, 1, T, WOOD_D)
    elif name == "leaf":
        noise_fill(d, LEAF, LEAF_D, (86, 150, 74, 255), 34)
    elif name in ("water_a", "water_b"):
        base = WATER if name == "water_a" else WATER_D
        rect(d, 0, 0, T, T, base)
        for x in range(T):
            y = 2 if name == "water_a" else 9
            if (x + (0 if name == "water_a" else 4)) % 8 < 4:
                px(d, x, y, (150, 200, 226, 190))
    elif name == "ore_metal":
        noise_fill(d, STONE, STONE_D, STONE_L, 18)
        for cx, cy in [(4, 5), (10, 9), (7, 12)]:
            rect(d, cx, cy, 3, 2, METAL); px(d, cx, cy, METAL_D)
    elif name == "ore_stone":
        noise_fill(d, STONE, STONE_D, STONE_L, 18)
        rect(d, 5, 7, 4, 3, (168, 150, 128, 255))
    elif name == "cobble":
        rect(d, 0, 0, T, T, STONE_D)
        for yy in range(0, T, 5):
            for xx in range(0, T, 5):
                rect(d, xx + 1, yy + 1, 4, 4, STONE)
                px(d, xx + 1, yy + 1, STONE_L)
    elif name == "plant":
        rect(d, 7, 8, 2, 8, (72, 120, 58, 255))
        rect(d, 4, 5, 3, 2, (96, 156, 72, 255))
        rect(d, 9, 3, 3, 2, (96, 156, 72, 255))
    tile_sheet.paste(cell, (i * T, 0))
tile_sheet.save(os.path.join(OUT, "tiles.png"))

# ---------- 道具 / 结构图集 32x32 网格 ----------
PROPS = ["tree", "palm", "campfire_a", "campfire_b", "shelter", "wreck", "raft", "heli"]
prop_sheet = Image.new("RGBA", (48 * len(PROPS), 64), CLEAR)
for i, name in enumerate(PROPS):
    cell = Image.new("RGBA", (48, 64), CLEAR)
    d = ImageDraw.Draw(cell)
    if name in ("tree", "palm"):
        rect(d, 22, 40, 6, 24, WOOD_D if name == "tree" else (140, 116, 82, 255))
        if name == "tree":
            for cy, w in [(8, 30), (18, 36), (28, 30)]:
                rect(d, 24 - w // 2, cy, w, 14, LEAF)
                for _ in range(30):
                    x = random.randrange(24 - w // 2, 24 + w // 2)
                    y = random.randrange(cy, cy + 14)
                    px(d, x, y, LEAF_D if random.random() < 0.4 else (86, 150, 74, 255))
        else:
            for k, ang in enumerate([-14, -6, 6, 14]):
                for t in range(14):
                    rect(d, 22 + int(ang * t / 9), 40 - t, 3, 1, (96, 150, 78, 255))
    elif name.startswith("campfire"):
        rect(d, 12, 50, 24, 4, STONE_D)
        rect(d, 16, 46, 16, 4, WOOD)
        hot = name.endswith("a")
        rect(d, 20, 36 if hot else 40, 8, 10 if hot else 6, FIRE2)
        rect(d, 22, 30 if hot else 34, 4, 8, FIRE1)
        px(d, 24, 28 if hot else 32, FIRE1)
    elif name == "shelter":
        rect(d, 6, 30, 36, 20, WOOD_D)
        for x in range(6, 42, 6): rect(d, x, 30, 2, 20, WOOD)
        d.polygon([6, 30, 24, 12, 42, 30], fill=LEAF)
    elif name == "wreck":
        rect(d, 4, 40, 40, 12, METAL_D)
        rect(d, 8, 32, 20, 10, METAL)
        rect(d, 30, 26, 4, 8, METAL_D)
        for _ in range(18):
            px(d, random.randrange(4, 44), random.randrange(28, 52), (150, 120, 90, 255))
    elif name == "raft":
        for y in range(40, 52, 4): rect(d, 6, y, 36, 3, WOOD)
        rect(d, 22, 22, 2, 20, WOOD_D)
        d.polygon([23, 24, 38, 30, 23, 38], fill=(226, 222, 200, 255))
    elif name == "heli":
        rect(d, 10, 34, 28, 12, METAL)
        rect(d, 34, 30, 12, 4, METAL_D)
        rect(d, 22, 28, 3, 8, METAL_D)
        rect(d, 6, 26, 36, 3, METAL_D)
        rect(d, 16, 44, 4, 6, STONE_D); rect(d, 30, 44, 4, 6, STONE_D)
    prop_sheet.paste(cell, (i * 48, 0))
prop_sheet.save(os.path.join(OUT, "props.png"))

# ---------- 图集元数据 ----------
with open(os.path.join(OUT, "atlas.json"), "w", encoding="utf-8") as f:
    import json
    json.dump({
        "player": {"path": "player.png", "fw": 16, "fh": 24, "frames": FRAMES,
                   "idle": [0, 1], "walk": [2, 3, 4, 5, 6, 7], "jump": [8], "fall": [9],
                   "swing": [10, 11]},
        "tiles": {"path": "tiles.png", "size": 16, "names": tiles},
        "props": {"path": "props.png", "w": 48, "h": 64, "names": PROPS},
    }, f, ensure_ascii=False, indent=2)

print("art ok:", sorted(os.listdir(OUT)))
