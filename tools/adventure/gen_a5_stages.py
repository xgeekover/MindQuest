#!/usr/bin/env python3
"""모험 모드 A5 스테이지 지도 만들기(세 세계 12스테이지 중 새 9개·보스 방 2개).

지도는 손으로 그린 구간을 이어 붙여 만든다. 글자 뜻은 StageGrid(scripts/domain/adventure/stage_grid.gd):
  . 빈칸  # 땅  = 얇은 발판  ^ 가시  ~ 물  % 무너지는 구름  < > 데이터 벨트  w 바람 구멍  h 숨은 발판  | 덩굴 벽
  o 빛 조각  E 흐림이  G 문지기 흐림이  L 등불(다시 시작 자리)  F 열매(하트)  H 깃털(힌트)  B 통통 꽃  C 도감 카드

쓰는 법:
  python3 tools/adventure/gen_a5_stages.py          # 지도를 화면에 보여 줌
  python3 tools/adventure/gen_a5_stages.py --write  # content/packs/adventure/stages.json에 반영
기존 w1_s1은 그대로 두고, w1_boss는 order만 4로 바꾼다(세계 1에 스테이지가 3개가 되므로).
"""
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
STAGES = os.path.join(ROOT, "content", "packs", "adventure", "stages.json")
H = 12


class Map:
    def __init__(self, w):
        self.w = w
        self.g = [["."] * w for _ in range(H)]

    def fill(self, c0, c1, r0, r1, ch):
        for r in range(r0, r1 + 1):
            for c in range(c0, c1 + 1):
                self.g[r][c] = ch

    def ground(self, c0, c1, top, ch="#"):
        """c0~c1열을 top줄부터 바닥까지 땅으로. 서는 줄은 top-1."""
        self.fill(c0, c1, top, H - 1, "#")
        if ch != "#":
            self.fill(c0, c1, top, top, ch)

    def put(self, c, r, ch):
        assert self.g[r][c] == ".", "(%d,%d)에 이미 '%s'" % (c, r, self.g[r][c])
        self.g[r][c] = ch

    def row(self, c0, c1, r, ch):
        for c in range(c0, c1 + 1):
            self.g[r][c] = ch

    def shards(self, cols, r):
        for c in cols:
            self.put(c, r, "o")

    def rows(self):
        return ["".join(x) for x in self.g]


def arena():
    """보스 방(19×12, 셈셈 들판 보스 방과 같은 모양)."""
    return ["#" + "." * 17 + "#"] * 10 + ["#" * 19] * 2


# ------------------------------------------------------------------ 세계 1 셈셈 들판

def w1_s2():
    """통통 꽃 언덕: 통통 꽃으로 높은 선반, 가시 건너기, 한 칸씩 오르는 언덕."""
    m = Map(88)
    m.ground(0, 15, 10)
    m.shards([3, 4, 5], 9)
    m.put(10, 9, "E")
    m.put(13, 9, "H")
    # 16~17 구멍
    m.ground(18, 33, 10)
    m.row(24, 25, 10, "^")
    m.shards([24, 25], 7)
    m.put(21, 9, "E")
    m.put(29, 9, "B")                 # 통통 꽃 → 얇은 선반(높이 3)
    m.row(30, 33, 7, "=")
    m.shards([30, 31, 32, 33], 6)
    m.ground(34, 47, 9)
    m.put(36, 8, "L")
    m.shards([39, 40, 41], 8)
    m.put(45, 8, "G")
    m.ground(48, 55, 8)
    m.put(51, 7, "F")
    m.shards([53, 54], 7)
    # 56~57 구멍
    m.ground(58, 71, 9)
    m.put(62, 8, "E")
    m.row(66, 68, 6, "#")             # 도감 턱(땅보다 3칸 위): 구름 장화
    m.put(67, 5, "C")
    m.shards([59, 60], 8)
    m.ground(72, 87, 10)
    m.put(74, 9, "L")
    m.shards([76, 77, 78], 9)
    m.put(80, 9, "E")
    return {
        "id": "w1_s2", "world": "w1", "kind": "stage", "order": 2, "title": "통통 꽃 언덕",
        "rows": m.rows(), "spawn": [1, 9], "goal": [84, 9], "movers": [],
        "enemies": {"E": "hurimi", "G": "hurimi_big"},
        "codex": "cx_adv_w1_s2", "codex_needs_tool": "tool_cloud_boots",
        "topics": {"1": ["m1_multable", "m1_pattern"], "2": ["m2_muldiv", "m2_bigops"], "3": ["m3_factor", "m3_mixed"]},
        "music": "adv_field",
    }


def w1_s3():
    """저울 연못: 징검돌로 연못 건너기, 저울 접시로 높은 선반(꼭 가지 않아도 됨)."""
    m = Map(88)
    m.ground(0, 13, 10)
    m.shards([3, 4], 9)
    m.put(8, 9, "E")
    # 연못: 물(10줄)과 징검돌
    m.fill(14, 27, 10, 10, "~")
    m.fill(14, 27, 11, 11, "#")
    for c0 in (16, 20, 24):
        m.row(c0, c0 + 1, 10, "#")
        m.shards([c0, c0 + 1], 8)
    m.ground(28, 43, 10)
    m.put(30, 9, "L")
    m.put(36, 9, "E")
    m.put(41, 9, "G")
    # 저울 마당: 작은 턱(높이 1) → 저울 접시 A·B(높이 2) → 얇은 선반(높이 4)
    m.ground(44, 57, 10)
    m.row(44, 45, 9, "#")
    m.row(54, 57, 6, "=")
    m.shards([54, 55, 56, 57], 5)
    m.shards([49, 50, 51], 9)
    m.ground(58, 71, 10)
    m.put(62, 9, "E")
    m.put(66, 9, "F")
    m.row(68, 70, 7, "#")             # 도감 턱(땅보다 3칸 위): 구름 장화
    m.put(69, 6, "C")
    m.ground(72, 87, 10)
    m.put(74, 9, "L")
    m.shards([76, 77], 9)
    m.put(80, 9, "E")
    return {
        "id": "w1_s3", "world": "w1", "kind": "stage", "order": 3, "title": "저울 연못",
        "rows": m.rows(), "spawn": [1, 9], "goal": [84, 9], "movers": [],
        "scales": [{"id": "scale1", "a": [47, 7], "b": [51, 7], "w": 2, "drop": 1.5}],
        "enemies": {"E": "hurimi", "G": "hurimi_big"},
        "codex": "cx_adv_w1_s3", "codex_needs_tool": "tool_cloud_boots",
        "topics": {"1": ["m1_clock", "m1_addsub"], "2": ["m2_angles", "m2_fraction"], "3": ["m3_area", "m3_ratio"]},
        "music": "adv_field",
    }


# ------------------------------------------------------------------ 세계 2 반짝 회로 동굴

def lantern_card(m, c, ground_top):
    """랜턴 카드: 숨은 발판(땅보다 3칸 위) → 카드 선반(땅보다 6칸 위). 구름 장화만으로는 못 닿는다."""
    m.row(c, c + 1, ground_top - 3, "h")
    m.row(c + 3, c + 5, ground_top - 6, "#")
    m.put(c + 4, ground_top - 7, "C")


def w2_s1():
    """구름 다리 통로: 밟으면 무너지는 구름 다리."""
    m = Map(88)
    m.ground(0, 11, 10)
    m.shards([3, 4], 9)
    m.put(7, 9, "E")
    m.row(12, 17, 10, "%")            # 구름 다리(아래는 낭떠러지)
    m.shards([13, 15, 17], 9)
    m.ground(18, 29, 10)
    m.put(20, 9, "L")
    m.put(25, 9, "E")
    m.ground(30, 37, 9)
    m.row(33, 36, 6, "%")
    m.shards([33, 34, 35, 36], 5)
    m.row(38, 41, 9, "%")
    m.ground(42, 55, 9)
    m.put(45, 8, "F")
    m.put(50, 8, "G")
    m.row(57, 60, 8, "%")             # 한 칸 위 구름 다리
    m.shards([58, 59], 7)
    m.ground(62, 87, 8)
    m.put(64, 7, "E")
    lantern_card(m, 67, 8)
    m.put(74, 7, "L")
    m.shards([76, 77], 7)
    m.put(79, 7, "E")
    return {
        "id": "w2_s1", "world": "w2", "kind": "stage", "order": 1, "title": "구름 다리 통로",
        "rows": m.rows(), "spawn": [1, 9], "goal": [84, 7], "movers": [],
        "enemies": {"E": "hurimi_dots", "G": "hurimi_dots_big"},
        "codex": "cx_adv_w2_s1", "codex_needs_tool": "tool_lantern",
        "topics": {"1": ["d1_pc", "d1_habit"], "2": ["d2_files", "d2_search"], "3": ["d3_ai", "d3_algorithm"]},
        "music": "adv_field",
    }


def w2_s2():
    """데이터 벨트 공장: 미는 벨트와 거스르는 벨트."""
    m = Map(88)
    m.ground(0, 9, 10)
    m.shards([3, 4], 9)
    m.put(6, 9, "E")
    m.ground(10, 19, 10, ">")         # 미는 벨트는 구멍 앞 두 칸 땅에서 끝난다
    m.ground(20, 21, 10)
    m.shards([12, 14, 16, 18], 9)
    m.ground(24, 33, 10)
    m.put(25, 9, "L")
    m.put(29, 9, "E")
    m.ground(34, 45, 10, "<")
    m.shards([37, 39, 41], 8)
    m.ground(46, 55, 9)
    m.put(48, 8, "F")
    m.put(52, 8, "G")
    m.ground(58, 69, 9, ">")
    m.shards([60, 63, 66], 8)
    m.ground(70, 87, 9)
    m.put(71, 8, "L")
    m.put(74, 8, "E")
    lantern_card(m, 77, 9)
    m.put(83, 8, "o")
    return {
        "id": "w2_s2", "world": "w2", "kind": "stage", "order": 2, "title": "데이터 벨트 공장",
        "rows": m.rows(), "spawn": [1, 9], "goal": [85, 8], "movers": [],
        "enemies": {"E": "hurimi_dots", "G": "hurimi_dots_big"},
        "codex": "cx_adv_w2_s2", "codex_needs_tool": "tool_lantern",
        "topics": {"1": ["d1_privacy", "d1_manners"], "2": ["d2_password", "d2_cyber"], "3": ["d3_security", "d3_infocheck"]},
        "music": "adv_field",
    }


def w2_s3():
    """깜빡 회로 길: 구름·벨트·얇은 발판을 섞은 길."""
    m = Map(88)
    m.ground(0, 9, 10)
    m.shards([3, 4], 9)
    m.put(6, 9, "E")
    m.row(10, 13, 10, "%")
    m.ground(14, 25, 10, ">")
    m.shards([16, 19, 22], 9)
    m.ground(26, 35, 9)
    m.put(27, 8, "L")
    m.put(31, 8, "E")
    m.row(37, 38, 8, "=")
    m.shards([37, 38], 7)
    m.ground(40, 51, 9)
    m.put(42, 8, "F")
    m.put(47, 8, "G")
    m.row(52, 57, 9, "%")
    m.shards([53, 55, 57], 8)
    m.ground(58, 59, 9)
    m.ground(60, 67, 9, "<")
    m.ground(68, 87, 9)
    m.put(69, 8, "L")
    m.put(71, 8, "E")
    lantern_card(m, 74, 9)
    m.put(81, 8, "E")
    return {
        "id": "w2_s3", "world": "w2", "kind": "stage", "order": 3, "title": "깜빡 회로 길",
        "rows": m.rows(), "spawn": [1, 9], "goal": [85, 8], "movers": [],
        "enemies": {"E": "hurimi_dots", "G": "hurimi_dots_big"},
        "codex": "cx_adv_w2_s3", "codex_needs_tool": "tool_lantern",
        "topics": {"1": ["d1_pc", "d1_privacy"], "2": ["d2_files", "d2_password"], "3": ["d3_copyright", "d3_algorithm"]},
        "music": "adv_field",
    }


# ------------------------------------------------------------------ 세계 3 새싹 탐구 숲

def vine_card(m, col):
    """덩굴 카드: 땅(10줄)에서 6칸 위 턱. 덩굴(col열 4~7줄, 땅에는 닿지 않음)을 덩굴 장갑으로만 오른다.
    카드는 3줄(2줄이면 화면 위 HUD에 가린다)."""
    m.fill(col, col, 4, 7, "|")
    m.row(col + 1, col + 2, 4, "#")
    m.put(col + 1, 3, "C")


def wind(m, c0, c1, top_row, cap_row, ground_top):
    """바람 구멍: c0~c1열 top_row~(ground_top-1)줄에 바람, 그 위 cap_row에 얇은 뚜껑."""
    m.fill(c0, c1, top_row, ground_top - 1, "w")
    m.row(c0, c1, cap_row, "=")
    m.fill(c0, c1, ground_top, H - 1, "#")


def w3_s1():
    """바람 새싹 길: 바람 구멍을 타고 높은 언덕으로."""
    m = Map(88)
    m.ground(0, 11, 10)
    vine_card(m, 3)
    m.put(7, 9, "E")
    m.shards([9, 10], 9)
    wind(m, 12, 13, 6, 5, 10)         # 높이 0 → 5
    m.ground(14, 25, 5)
    m.put(16, 4, "L")
    m.put(20, 4, "E")
    m.shards([22, 23, 24], 4)
    m.ground(28, 39, 7)
    m.put(30, 6, "F")
    m.put(35, 6, "G")
    m.ground(40, 47, 10)
    m.put(44, 9, "E")
    m.shards([41, 42], 9)
    wind(m, 48, 49, 5, 4, 10)         # 높이 0 → 6
    m.ground(50, 63, 4)
    m.put(52, 3, "L")
    m.put(58, 3, "E")
    m.shards([54, 55, 61], 3)
    m.ground(66, 87, 6)
    m.shards([68, 69, 70], 5)
    m.put(74, 5, "E")
    return {
        "id": "w3_s1", "world": "w3", "kind": "stage", "order": 1, "title": "바람 새싹 길",
        "rows": m.rows(), "spawn": [1, 9], "goal": [84, 5], "movers": [],
        "enemies": {"E": "hurimi_leaf", "G": "hurimi_leaf_big"},
        "codex": "cx_adv_w3_s1", "codex_needs_tool": "tool_vine_gloves",
        "topics": {"1": ["s1_living", "s1_season"], "2": ["s2_lifecycle", "s3_ecosystem"], "3": ["s3_body", "s3_solution"]},
        "music": "adv_field",
    }


def w3_s2():
    """버섯 숲 저울: 저울 접시와 바람, 높은 구름 다리."""
    m = Map(88)
    m.ground(0, 11, 10)
    vine_card(m, 3)
    m.put(8, 9, "E")
    m.ground(14, 25, 10)
    m.put(15, 9, "L")
    m.row(23, 26, 5, "=")             # 저울로 닿는 선반(높이 5)
    m.shards([23, 24, 25, 26], 4)
    m.put(24, 9, "E")
    m.ground(28, 39, 10)
    m.put(30, 9, "F")
    m.put(36, 9, "G")
    wind(m, 40, 41, 6, 5, 10)         # 높이 0 → 5
    m.ground(42, 55, 5)
    m.put(44, 4, "L")
    m.put(48, 4, "E")
    m.shards([50, 51], 4)
    m.row(56, 61, 5, "%")             # 높은 구름 다리
    m.shards([57, 59, 61], 4)
    m.ground(62, 71, 5)
    m.put(66, 4, "E")
    m.ground(74, 87, 8)
    m.shards([76, 77, 78], 7)
    return {
        "id": "w3_s2", "world": "w3", "kind": "stage", "order": 2, "title": "버섯 숲 저울",
        "rows": m.rows(), "spawn": [1, 9], "goal": [85, 7], "movers": [],
        "scales": [{"id": "scale1", "a": [16, 7], "b": [20, 7], "w": 2, "drop": 1.5}],
        "enemies": {"E": "hurimi_leaf", "G": "hurimi_leaf_big"},
        "codex": "cx_adv_w3_s2", "codex_needs_tool": "tool_vine_gloves",
        "topics": {"1": ["s1_materials", "s1_safety"], "2": ["s2_states", "s2_magnet"], "3": ["s3_electric", "s3_solution"]},
        "music": "adv_field",
    }


def w3_s3():
    """졸음 안개 숲길: 벨트·바람·구름·숨은 발판을 모두 지나는 길."""
    m = Map(88)
    m.ground(0, 11, 10)
    m.shards([3, 4], 9)
    m.put(7, 9, "E")
    m.ground(12, 19, 10, ">")
    m.ground(20, 21, 10)
    m.shards([14, 17, 20], 9)
    m.ground(24, 33, 10)
    m.put(25, 9, "L")
    m.put(29, 9, "E")
    wind(m, 34, 35, 8, 7, 10)         # 높이 0 → 3
    m.ground(36, 43, 7)
    m.row(38, 39, 4, "h")             # 랜턴으로 보이는 숨은 발판(꼭 가지 않아도 됨)
    m.shards([38, 39], 3)
    m.put(41, 6, "G")
    m.ground(46, 55, 10)
    vine_card(m, 51)                  # 높은 언덕(43열)에서 두 번 뛰기로 닿지 않게 멀리
    m.put(48, 9, "E")
    m.row(56, 59, 10, "%")
    m.ground(60, 69, 9)
    m.row(62, 67, 9, "<")
    m.put(61, 8, "F")
    m.put(69, 8, "E")
    wind(m, 70, 71, 6, 5, 9)          # 높이 1 → 5
    m.ground(72, 87, 5)
    m.put(73, 4, "L")
    m.shards([76, 77], 4)
    m.put(79, 4, "E")
    return {
        "id": "w3_s3", "world": "w3", "kind": "stage", "order": 3, "title": "졸음 안개 숲길",
        "rows": m.rows(), "spawn": [1, 9], "goal": [85, 4], "movers": [],
        "enemies": {"E": "hurimi_leaf", "G": "hurimi_leaf_big"},
        "codex": "cx_adv_w3_s3", "codex_needs_tool": "tool_vine_gloves",
        "topics": {"1": ["s1_season", "s1_living"], "2": ["s3_space", "s2_earth"], "3": ["s3_body", "s3_electric"]},
        "music": "adv_field",
    }


def bosses():
    w2 = {
        "id": "w2_boss", "world": "w2", "kind": "boss", "order": 4, "title": "얽힘이 회로방",
        "rows": arena(), "spawn": [3, 9], "boss": [14, 9], "boss_enemy": "eolkimi",
        "topics": {"1": ["d1_pc", "d1_privacy", "d1_habit"], "2": ["d2_files", "d2_password", "d2_search"],
                   "3": ["d3_ai", "d3_security", "d3_algorithm"]},
        "music": "adv_field",
    }
    w3 = {
        "id": "w3_boss", "world": "w3", "kind": "boss", "order": 4, "title": "졸음 안개 둥지",
        "rows": arena(), "spawn": [3, 9], "boss": [14, 9], "boss_enemy": "owl",
        "topics": {"1": ["s1_living", "s1_season", "s1_materials"], "2": ["s2_lifecycle", "s2_states", "s2_earth"],
                   "3": ["s3_body", "s3_electric", "s3_solution"]},
        "music": "adv_field",
    }
    return [w2, w3]


ORDER = ["w1_s1", "w1_s2", "w1_s3", "w1_boss", "w2_s1", "w2_s2", "w2_s3", "w2_boss", "w3_s1", "w3_s2", "w3_s3", "w3_boss"]


def build():
    return [w1_s2(), w1_s3(), w2_s1(), w2_s2(), w2_s3(), w3_s1(), w3_s2(), w3_s3()] + bosses()


def main():
    new = build()
    for st in new:
        print("== %s %s (%d×%d)" % (st["id"], st["title"], len(st["rows"][0]), len(st["rows"])))
        print("   " + "".join(str(c // 10) for c in range(len(st["rows"][0]))))
        print("   " + "".join(str(c % 10) for c in range(len(st["rows"][0]))))
        for i, r in enumerate(st["rows"]):
            print("%2d %s" % (i, r))
    if "--write" not in sys.argv:
        return
    old = json.load(open(STAGES, encoding="utf-8"))
    by_id = {s["id"]: s for s in old}
    by_id["w1_boss"]["order"] = 4
    for st in new:
        by_id[st["id"]] = st
    out = [by_id[i] for i in ORDER]
    with open(STAGES, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("stages.json: %d개 스테이지" % len(out))


if __name__ == "__main__":
    main()
