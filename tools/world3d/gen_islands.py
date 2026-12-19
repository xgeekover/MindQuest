#!/usr/bin/env python3
"""W4·W5 3D 탐험 섬 세 개의 블록 지도를 content/packs/adventure/islands.json에 쓴다.

손으로 정한 상자(op) 목록이라 무작위가 없다. 좌표는 칸(x 동쪽, z 남쪽, y 위). 섬 바닥은 y=0·y=1, 걷는 높이(발)는 y=2.
세 섬 모두 같은 틀: 구역 3개가 서쪽→동쪽 한 줄(x 0~27, 32~59, 64~91), 구역 사이 네 칸 틈에 다리, 울타리 가운데 두 칸(z 15~16)을
큰 흐림이가 막는다. 구역 = 옆 시점 스테이지 id(같은 기록·별·도감 카드, OD-W02 B). 섬 둘레·켜지 않은 구역 틈은 보이지 않는 벽(IslandMap).
  - isl_w1 셈셈 들판(W4): 들판·꽃 언덕·연못. 색 블록. 도감 카드는 세 칸 돌기둥(구름 장화).
  - isl_w2 반짝 회로 동굴(W5): 회색 바닥·빛 회로 줄·돌 벽, 구름 다리 구덩이, 데이터 벨트 단, 회로 미로. 빛 블록.
    도감 카드는 다섯 칸 돌기둥 위, 등불 랜턴이 있으면 숨은 빛 발판 둘이 보여 오른다(tool_cells).
  - isl_w3 새싹 탐구 숲(W5): 잔디·이끼·꽃·버섯, 숲길, 버섯 단, 안개 연못. 자연 블록.
    도감 카드는 다섯 칸 이끼 벽 위, 덩굴 장갑이 있으면 덩굴 잎 발판 둘이 생겨 오른다(tool_cells).
  python3 tools/world3d/gen_islands.py            # 파일 쓰기
  python3 tools/world3d/gen_islands.py --check    # 지금 파일과 같은지만 보기
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "content", "packs", "adventure", "islands.json")


class Ops:
    def __init__(self):
        self.ops = []

    def box(self, a, b, block):
        self.ops.append({"op": "box", "a": list(a), "b": list(b), "block": block})

    def clear(self, a, b):
        self.ops.append({"op": "clear", "a": list(a), "b": list(b)})

    def dot(self, x, y, z, block):
        self.box((x, y, z), (x, y, z), block)

    def tree(self, x, z, h=3, y=2, leaves="leaves"):
        self.box((x, y, z), (x, y + h - 1, z), "log")
        self.box((x - 2, y + h - 1, z - 2), (x + 2, y + h, z + 2), leaves)
        self.box((x - 1, y + h + 1, z - 1), (x + 1, y + h + 1, z + 1), leaves)

    def hedge(self, x, z0, z1, gap, block="leaves"):
        # 네 칸 높이 울타리(뛰어넘을 수 없음, 구름 장화 세 칸으로도). gap = 큰 흐림이가 막는 두 칸 z
        if gap[0] > z0:
            self.box((x, 2, z0), (x, 5, gap[0] - 1), block)
        if gap[1] < z1:
            self.box((x, 2, gap[1] + 1), (x, 5, z1), block)

    def ground(self, x0, x1, z0=0, z1=31, under="dirt", top="grass"):
        self.box((x0, 0, z0), (x1, 0, z1), under)
        self.box((x0, 1, z0), (x1, 1, z1), top)

    def ledge(self, x, z):
        # W4 도감 카드 받침: 세 칸 높이 돌기둥(2×2). 구름 장화(세 칸 점프)가 있어야 오른다.
        self.box((x, 2, z), (x + 1, 4, z + 1), "stone")

    def tall_ledge(self, x, z, block):
        # W5 도감 카드 받침: 다섯 칸 높이 기둥(2×2, 서 있는 높이 7). 구름 장화로도 못 오르고, 도구 발판(tool_cells)으로 오른다.
        self.box((x, 2, z), (x + 1, 6, z + 1), block)


def tool_steps(x, z):
    """다섯 칸 기둥 바로 동쪽(x)부터 놓이는 도구 발판 두 칸: 기둥 옆 칸은 서 있는 높이 6, 그 옆은 4(보통 점프로 두 칸씩)."""
    return [[x, 5, z], [x + 1, 3, z]]


# ================================================================ 섬 1 셈셈 들판 (W4, 바꾸지 않음)
def island_w1():
    o = Ops()
    # ------------------------------------------------------------ 구역 1 들판 입구 (x 0..27)
    o.ground(0, 27)
    o.box((6, 2, 21), (11, 2, 27), "grass")      # 낮은 언덕(한 칸)
    o.box((8, 3, 23), (10, 3, 26), "grass")
    o.ledge(2, 2)
    o.hedge(20, 0, 31, (15, 16))
    o.tree(14, 3)
    o.tree(4, 28, 3)
    o.box((17, 2, 26), (17, 2, 26), "sapling")
    o.box((12, 2, 17), (12, 2, 17), "sapling")
    # ------------------------------------------------------------ 구역 2 통통 꽃 언덕 (x 32..59)
    o.ground(32, 59)
    o.box((48, 2, 4), (59, 2, 25), "grass")       # 언덕 세 층(한 칸씩)
    o.box((51, 3, 6), (59, 3, 23), "grass")
    o.box((54, 4, 8), (59, 4, 21), "grass")
    o.ledge(34, 28)
    o.hedge(44, 0, 31, (15, 16))
    o.tree(38, 3)
    for z in (6, 10, 20):
        o.box((46, 2, z), (46, 2, z), "sapling")
    o.box((35, 2, 13), (35, 2, 13), "sapling")
    # ------------------------------------------------------------ 구역 3 저울 연못 (x 64..91)
    o.ground(64, 91)
    o.box((70, 1, 8), (79, 1, 21), "water")       # 연못(헤엄, 바닥은 흙)
    o.box((69, 2, 7), (80, 2, 7), "sand")         # 연못 둘레 모래
    o.box((69, 2, 22), (80, 2, 22), "sand")
    o.ledge(66, 3)
    o.hedge(84, 0, 31, (15, 16))
    o.tree(88, 26)
    o.box((82, 2, 4), (82, 2, 4), "campfire")
    zones = [
        {"stage": "w1_s1", "x": [0, 27], "start": [3, 2, 16], "lantern": [25, 2, 16],
         "enemies": [
             {"id": "i1z1_e1", "kind": "hurimi", "a": [8, 2, 10], "b": [14, 2, 10]},
             {"id": "i1z1_e2", "kind": "hurimi", "a": [14, 2, 20], "b": [14, 2, 27]},
             {"id": "i1z1_e3", "kind": "hurimi", "a": [3, 2, 21], "b": [3, 2, 25]},
             {"id": "i1z1_g", "kind": "hurimi_big", "at": [20, 2, 15]}],
         "shards": [[5, 2, 12], [10, 2, 6], [16, 2, 14], [9, 4, 24], [7, 3, 22], [17, 2, 22], [23, 2, 10], [23, 2, 22]],
         "chest": {"id": "i1_chest1", "at": [12, 2, 4], "block": "c_red"},
         "codex_at": [2, 5, 2],
         "bridge": {"a": [28, 1, 15], "b": [31, 1, 16], "block": "plank"}},
        {"stage": "w1_s2", "x": [32, 59], "start": [33, 2, 15], "lantern": [57, 5, 15],
         "enemies": [
             {"id": "i1z2_e1", "kind": "hurimi", "a": [35, 2, 6], "b": [41, 2, 6]},
             {"id": "i1z2_e2", "kind": "hurimi", "a": [35, 2, 24], "b": [41, 2, 24]},
             {"id": "i1z2_e3", "kind": "hurimi", "a": [52, 4, 9], "b": [52, 4, 20]},
             {"id": "i1z2_g", "kind": "hurimi_big", "at": [44, 2, 15]}],
         "shards": [[37, 2, 11], [39, 2, 19], [42, 2, 3], [47, 2, 28], [49, 3, 6], [53, 3, 24], [56, 5, 10], [56, 5, 20]],
         "chest": {"id": "i1_chest2", "at": [38, 2, 28], "block": "c_yellow"},
         "codex_at": [34, 5, 28],
         "bridge": {"a": [60, 1, 28], "b": [63, 1, 29], "block": "plank"}},
        {"stage": "w1_s3", "x": [64, 91], "start": [65, 2, 28], "lantern": [88, 2, 16],
         "enemies": [
             {"id": "i1z3_e1", "kind": "hurimi", "a": [68, 2, 25], "b": [80, 2, 25]},
             {"id": "i1z3_e2", "kind": "hurimi", "a": [82, 2, 6], "b": [82, 2, 12]},
             {"id": "i1z3_e3", "kind": "hurimi", "a": [68, 2, 3], "b": [78, 2, 3]},
             {"id": "i1z3_g", "kind": "hurimi_big", "at": [84, 2, 15]}],
         "shards": [[72, 1, 10], [77, 1, 19], [74, 1, 14], [66, 2, 15], [81, 2, 18], [70, 2, 29], [87, 2, 8], [87, 2, 24]],
         "chest": {"id": "i1_chest3", "at": [76, 2, 28], "block": "c_blue"},
         "codex_at": [66, 5, 3],
         "bridge": None},
    ]
    return {
        "id": "isl_w1",
        "world": "w1",
        "title": "셈셈 들판 섬",
        "walk_y": 2,
        "fog_y": 0.6,
        "z": [0, 31],
        "ops": o.ops,
        "zones": zones,
        "boss_door": {"at": [89, 2, 4], "stage": "w1_boss"},
        "piece_order": ["c_orange", "c_green", "c_sky", "c_pink", "c_purple", "c_lime", "c_mint", "c_navy",
                        "c_peach", "c_cream", "c_brown", "c_lilac", "c_black"],
        "unlock_give": 16,
        "pieces_per_block": 3,
        "piece_coins": 3,
    }


# W5에서 섬 1에 더하는 칸(지도 상자 목록은 W4 그대로 둔다)
W1_EXTRA = {
    "block_group": "color",
    "boss_blocks": ["pillar_white", "fence_wood", "window_wood"],
    "boss_yard": {"floor": "grass", "under": "dirt", "rim": "leaves", "deco": ["sapling", "flower_yellow"], "sky": "#dff1ff"},
}


# ================================================================ 섬 2 반짝 회로 동굴 (W5)
def island_w2():
    o = Ops()
    G = dict(under="stone", top="gray")
    # ------------------------------------------------------------ 구역 1 구름 다리 통로 (x 0..27)
    o.ground(0, 27, **G)
    o.box((0, 1, 15), (19, 1, 16), "lamp_mint")       # 가운데 빛 회로 줄(바닥과 같은 높이)
    o.clear((8, 0, 4), (15, 1, 27))                    # 구름 구덩이(떨어지면 서 있던 자리로)
    o.box((8, 1, 10), (15, 1, 10), "white")            # 구름 다리 두 줄(한 칸 폭)
    o.box((8, 1, 21), (15, 1, 21), "white")
    o.box((8, 1, 15), (15, 1, 16), "white")            # 가운데 넓은 구름 길(회로 줄을 잇는다)
    o.tall_ledge(2, 2, "stone")
    o.hedge(20, 0, 31, (15, 16), "charcoal")
    for z in (2, 29):
        o.dot(20, 6, z, "lamp_sky")
    o.box((24, 2, 28), (26, 3, 30), "stone")           # 돌무더기(장식)
    o.dot(25, 4, 29, "lamp_warm")
    # ------------------------------------------------------------ 구역 2 데이터 벨트 공장 (x 32..59)
    o.ground(32, 59, **G)
    for z in (5, 11, 20, 26):                          # 데이터 벨트(한 칸 높이 줄, 저절로 오른다)
        o.box((34, 2, z), (42, 2, z), "charcoal")
        o.dot(36, 2, z, "lamp_mint")
        o.dot(40, 2, z, "lamp_mint")
    o.box((48, 2, 4), (59, 2, 27), "gray")             # 공장 단 두 층
    o.box((52, 3, 8), (59, 3, 23), "gray")
    o.box((48, 2, 15), (51, 2, 16), "lamp_mint")
    o.tall_ledge(34, 28, "stone")
    o.hedge(44, 0, 31, (15, 16), "charcoal")
    for z in (2, 29):
        o.dot(44, 6, z, "lamp_violet")
    # ------------------------------------------------------------ 구역 3 깜빡 회로 길 (x 64..91)
    o.ground(64, 91, **G)
    for x in (69, 75, 81):                             # 회로 칸막이(두 칸 높이, 사이로 다닌다)
        o.box((x, 2, 4), (x, 3, 12), "charcoal")
        o.box((x, 2, 19), (x, 3, 27), "charcoal")
        o.dot(x, 4, 4, "lamp_pink")
        o.dot(x, 4, 27, "lamp_pink")
    o.box((64, 1, 15), (83, 1, 16), "lamp_mint")
    o.tall_ledge(66, 2, "stone")
    o.hedge(84, 0, 31, (15, 16), "charcoal")
    o.box((88, 2, 27), (90, 2, 29), "stone")
    o.dot(89, 3, 28, "lamp_white")
    zones = [
        {"stage": "w2_s1", "x": [0, 27], "start": [3, 2, 16], "lantern": [25, 2, 16],
         "enemies": [
             {"id": "i2z1_e1", "kind": "hurimi_dots", "a": [3, 2, 6], "b": [6, 2, 6]},
             {"id": "i2z1_e2", "kind": "hurimi_dots", "a": [17, 2, 4], "b": [17, 2, 12]},
             {"id": "i2z1_e3", "kind": "hurimi_dots", "a": [17, 2, 20], "b": [17, 2, 27]},
             {"id": "i2z1_g", "kind": "hurimi_dots_big", "at": [20, 2, 15]}],
         "shards": [[5, 2, 12], [10, 2, 10], [13, 2, 21], [11, 2, 16], [4, 2, 26], [17, 2, 14], [23, 2, 10], [23, 2, 22]],
         "chest": {"id": "i2_chest1", "at": [3, 2, 28], "block": "lamp_warm"},
         "codex_at": [2, 7, 2],
         "bridge": {"a": [28, 1, 15], "b": [31, 1, 16], "block": "plank"}},
        {"stage": "w2_s2", "x": [32, 59], "start": [33, 2, 15], "lantern": [57, 4, 15],
         "enemies": [
             {"id": "i2z2_e1", "kind": "hurimi_dots", "a": [35, 2, 8], "b": [41, 2, 8]},
             {"id": "i2z2_e2", "kind": "hurimi_dots", "a": [35, 2, 23], "b": [41, 2, 23]},
             {"id": "i2z2_e3", "kind": "hurimi_dots", "a": [53, 4, 10], "b": [53, 4, 21]},
             {"id": "i2z2_g", "kind": "hurimi_dots_big", "at": [44, 2, 15]}],
         "shards": [[37, 3, 5], [39, 3, 26], [42, 2, 15], [47, 2, 2], [49, 3, 6], [50, 3, 25], [56, 4, 10], [56, 4, 21]],
         "chest": {"id": "i2_chest2", "at": [38, 2, 2], "block": "lamp_pink"},
         "codex_at": [34, 7, 28],
         "bridge": {"a": [60, 1, 28], "b": [63, 1, 29], "block": "plank"}},
        {"stage": "w2_s3", "x": [64, 91], "start": [65, 2, 28], "lantern": [88, 2, 16],
         "enemies": [
             {"id": "i2z3_e1", "kind": "hurimi_dots", "a": [72, 2, 5], "b": [72, 2, 12]},
             {"id": "i2z3_e2", "kind": "hurimi_dots", "a": [78, 2, 19], "b": [78, 2, 26]},
             {"id": "i2z3_e3", "kind": "hurimi_dots", "a": [66, 2, 21], "b": [66, 2, 25]},
             {"id": "i2z3_g", "kind": "hurimi_dots_big", "at": [84, 2, 15]}],
         "shards": [[72, 2, 15], [78, 2, 9], [67, 2, 15], [80, 2, 16], [72, 2, 23], [78, 2, 3], [87, 2, 8], [87, 2, 24]],
         "chest": {"id": "i2_chest3", "at": [82, 2, 28], "block": "star_lamp"},
         "codex_at": [66, 7, 2],
         "bridge": None},
    ]
    return {
        "id": "isl_w2",
        "world": "w2",
        "title": "반짝 회로 동굴 섬",
        "walk_y": 2,
        "fog_y": 0.6,
        "fog_color": "#d9def0",
        "z": [0, 31],
        "ops": o.ops,
        "zones": zones,
        "boss_door": {"at": [89, 2, 4], "stage": "w2_boss"},
        "tool_cells": [{"tool": "tool_lantern", "block": "lamp_sky",
                        "cells": tool_steps(4, 2) + tool_steps(36, 28) + tool_steps(68, 2)}],
        "block_group": "light",
        "piece_order": ["lamp_white", "lamp_mint", "lamp_sky", "lamp_violet", "moon_lamp"],
        "unlock_give": 16,
        "pieces_per_block": 3,
        "piece_coins": 3,
        "boss_blocks": ["pillar_stone", "fence_white", "lattice_white"],
        "boss_yard": {"floor": "gray", "under": "stone", "rim": "charcoal", "deco": ["lamp_mint", "lamp_sky"], "sky": "#e4e6f4"},
    }


# ================================================================ 섬 3 새싹 탐구 숲 (W5)
def island_w3():
    o = Ops()
    # ------------------------------------------------------------ 구역 1 바람 새싹 길 (x 0..27)
    o.ground(0, 27)
    o.box((2, 1, 14), (19, 1, 17), "sand")             # 숲길(바닥과 같은 높이)
    o.box((6, 2, 22), (12, 2, 28), "moss")             # 이끼 언덕
    o.box((8, 3, 24), (10, 3, 27), "moss")
    o.tall_ledge(2, 2, "moss")
    o.hedge(20, 0, 31, (15, 16))
    o.tree(14, 4)
    o.tree(4, 10, 3)
    for x, z in ((16, 22), (13, 19), (6, 18), (22, 27)):
        o.dot(x, 2, z, "flower_pink")
    for x, z in ((15, 9), (9, 13), (24, 4)):
        o.dot(x, 2, z, "flower_yellow")
    # ------------------------------------------------------------ 구역 2 버섯 숲 저울 (x 32..59)
    o.ground(32, 59)
    o.box((48, 2, 4), (59, 2, 27), "moss")             # 버섯 숲 단 두 층
    o.box((52, 3, 8), (59, 3, 23), "moss")
    for x, z in ((38, 7), (38, 24)):                    # 큰 버섯(줄기 통나무 + 갓 빨강, 장식)
        o.box((x, 2, z), (x, 4, z), "log")
        o.box((x - 1, 5, z - 1), (x + 1, 5, z + 1), "c_red")
    o.tall_ledge(34, 28, "moss")
    o.hedge(44, 0, 31, (15, 16))
    for x, z in ((47, 3), (41, 13), (36, 18), (55, 26)):
        o.dot(x, 2 if x < 48 else 3, z, "mushroom")
    o.dot(57, 4, 12, "flower_yellow")
    # ------------------------------------------------------------ 구역 3 졸음 안개 숲길 (x 64..91)
    o.ground(64, 91)
    o.box((70, 1, 8), (79, 1, 13), "water")            # 안개 연못(헤엄, 바닥은 흙)
    o.box((69, 2, 7), (80, 2, 7), "cobble")
    o.box((69, 2, 14), (80, 2, 14), "cobble")
    o.tall_ledge(66, 2, "moss")
    o.hedge(84, 0, 31, (15, 16))
    o.tree(74, 24, 4)
    o.tree(88, 27)
    o.tree(80, 20, 3)
    for x, z in ((68, 18), (72, 29), (82, 9)):
        o.dot(x, 2, z, "flower_pink")
    zones = [
        {"stage": "w3_s1", "x": [0, 27], "start": [3, 2, 16], "lantern": [25, 2, 16],
         "enemies": [
             {"id": "i3z1_e1", "kind": "hurimi_leaf", "a": [8, 2, 5], "b": [16, 2, 5]},
             {"id": "i3z1_e2", "kind": "hurimi_leaf", "a": [17, 2, 18], "b": [17, 2, 27]},
             {"id": "i3z1_e3", "kind": "hurimi_leaf", "a": [3, 2, 21], "b": [3, 2, 26]},
             {"id": "i3z1_g", "kind": "hurimi_leaf_big", "at": [20, 2, 15]}],
         "shards": [[5, 2, 12], [11, 2, 8], [16, 2, 14], [9, 4, 25], [7, 3, 23], [18, 2, 21], [23, 2, 10], [23, 2, 22]],
         "chest": {"id": "i3_chest1", "at": [12, 2, 2], "block": "flower_pink"},
         "codex_at": [2, 7, 2],
         "bridge": {"a": [28, 1, 15], "b": [31, 1, 16], "block": "log"}},
        {"stage": "w3_s2", "x": [32, 59], "start": [33, 2, 15], "lantern": [57, 4, 15],
         "enemies": [
             {"id": "i3z2_e1", "kind": "hurimi_leaf", "a": [35, 2, 11], "b": [42, 2, 11]},
             {"id": "i3z2_e2", "kind": "hurimi_leaf", "a": [35, 2, 21], "b": [42, 2, 21]},
             {"id": "i3z2_e3", "kind": "hurimi_leaf", "a": [53, 4, 10], "b": [53, 4, 21]},
             {"id": "i3z2_g", "kind": "hurimi_leaf_big", "at": [44, 2, 15]}],
         "shards": [[37, 2, 15], [40, 2, 3], [41, 2, 28], [47, 2, 15], [49, 3, 6], [50, 3, 25], [56, 4, 10], [56, 4, 21]],
         "chest": {"id": "i3_chest2", "at": [41, 2, 6], "block": "ice"},
         "codex_at": [34, 7, 28],
         "bridge": {"a": [60, 1, 28], "b": [63, 1, 29], "block": "log"}},
        {"stage": "w3_s3", "x": [64, 91], "start": [65, 2, 28], "lantern": [88, 2, 16],
         "enemies": [
             {"id": "i3z3_e1", "kind": "hurimi_leaf", "a": [68, 2, 17], "b": [80, 2, 17]},
             {"id": "i3z3_e2", "kind": "hurimi_leaf", "a": [82, 2, 3], "b": [82, 2, 8]},
             {"id": "i3z3_e3", "kind": "hurimi_leaf", "a": [69, 2, 4], "b": [78, 2, 4]},
             {"id": "i3z3_g", "kind": "hurimi_leaf_big", "at": [84, 2, 15]}],
         "shards": [[72, 1, 10], [77, 1, 11], [74, 2, 17], [66, 2, 15], [81, 2, 13], [70, 2, 29], [87, 2, 8], [87, 2, 22]],
         "chest": {"id": "i3_chest3", "at": [78, 2, 28], "block": "mushroom"},
         "codex_at": [66, 7, 2],
         "bridge": None},
    ]
    return {
        "id": "isl_w3",
        "world": "w3",
        "title": "새싹 탐구 숲 섬",
        "walk_y": 2,
        "fog_y": 0.6,
        "fog_color": "#e6f0e4",
        "z": [0, 31],
        "ops": o.ops,
        "zones": zones,
        "boss_door": {"at": [89, 2, 4], "stage": "w3_boss"},
        "tool_cells": [{"tool": "tool_vine_gloves", "block": "leaves",
                        "cells": tool_steps(4, 2) + tool_steps(36, 28) + tool_steps(68, 2)}],
        "block_group": "nature",
        "piece_order": ["moss", "cobble", "clay", "flower_yellow", "snow"],
        "unlock_give": 16,
        "pieces_per_block": 3,
        "piece_coins": 3,
        "boss_blocks": ["pillar_wood", "window_white", "lattice_wood"],
        "boss_yard": {"floor": "moss", "under": "dirt", "rim": "leaves", "deco": ["flower_pink", "mushroom"], "sky": "#e7f3e3"},
    }


def build():
    w1 = island_w1()
    w1.update(W1_EXTRA)
    return [w1, island_w2(), island_w3()]


if __name__ == "__main__":
    text = json.dumps(build(), ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        same = os.path.exists(OUT) and open(OUT, encoding="utf-8").read() == text
        print("same" if same else "different")
        sys.exit(0 if same else 1)
    open(OUT, "w", encoding="utf-8").write(text)
    print("wrote", OUT, "islands", len(build()), "ops", [len(i["ops"]) for i in build()])
