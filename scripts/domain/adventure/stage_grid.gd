class_name StageGrid
extends RefCounted
## 모험 스테이지 글자 지도 (T-A1-01, ADR-016, docs/adventure/02 §4).
## 데이터는 사람이 읽기 쉬운 "위에서부터 줄" 좌표 [열, 줄]로 적고,
## 모터는 "아래가 0, 위로 +"인 칸 좌표를 쓴다. 칸 (cx, cy)는 [cx, cx+1) × [cy, cy+1) 범위다.
## 지도 밖: 왼쪽·오른쪽은 벽(단단함), 아래는 낭떠러지(빈칸), 위는 빈칸.
## 순수 규칙이라 노드·파일을 쓰지 않는다.

const EMPTY := 0
const SOLID := 1
const ONEWAY := 2
const THORN := 3
const WATER := 4
## A5 장치·숨은 길(docs/adventure/01 §6)
const CLOUD := 5     # 무너지는 구름 발판(%): 얇은 발판처럼 밟히고, 1초 서 있으면 꺼졌다가 돌아온다(지역이 정함)
const BELT_L := 6    # 데이터 벨트(<): 단단한 땅, 위에 서면 왼쪽으로 민다
const BELT_R := 7    # 데이터 벨트(>): 단단한 땅, 위에 서면 오른쪽으로 민다
const WIND := 8      # 바람 구멍(w): 빈칸이지만 몸이 닿으면 위로 띄운다
const HIDDEN := 9    # 숨은 발판(h): 등불 랜턴이 없으면 빈칸, 있으면 얇은 발판(reveal_hidden)
const VINE := 10     # 덩굴 벽(|): 단단한 벽, 덩굴 장갑이 있으면 밀면서 오른다

const MAX_W := 240
const MAX_H := 24

## 칸 종류가 되는 글자
const TILE_CHARS := {".": EMPTY, "#": SOLID, "=": ONEWAY, "^": THORN, "~": WATER, "%": CLOUD, "<": BELT_L, ">": BELT_R, "w": WIND, "h": HIDDEN, "|": VINE}
## 칸은 빈칸으로 두고 물건 자리만 표시하는 글자
## A2: G 큰 흐림이(문지기), F 등불 열매, H 힌트 깃털, B 통통 꽃 / A4: C 모험 도감 카드
const MARK_CHARS := {"o": "shard", "E": "enemy", "L": "lantern", "G": "gate", "F": "fruit", "H": "feather", "B": "flower", "C": "codex"}

var width := 0
var height := 0
var tiles := PackedByteArray()
## [{kind, col, row}] 지도 글자로 표시된 물건(빛 조각·적 자리·등불 기둥)
var marks: Array = []
## 읽다가 찾은 문제(빈 배열이면 정상)
var errors: Array = []
## 숨은 발판 칸(모터 좌표 Vector2i). reveal_hidden이 HIDDEN↔ONEWAY로 바꾼다.
var hidden_cells: Array = []


## 글자 줄 목록을 읽는다. 문제가 있어도 읽을 수 있는 만큼 읽고 errors에 남긴다.
static func parse(rows: Array) -> StageGrid:
	var g := StageGrid.new()
	g.height = rows.size()
	if g.height == 0:
		g.errors.append("지도 줄이 없음")
		return g
	g.width = String(rows[0]).length()
	for r in rows.size():
		if String(rows[r]).length() != g.width:
			g.errors.append("%d번째 줄 길이 %d ≠ %d" % [r, String(rows[r]).length(), g.width])
	if g.width > MAX_W or g.height > MAX_H:
		g.errors.append("지도 크기 %d×%d가 한도 %d×%d를 넘음" % [g.width, g.height, MAX_W, MAX_H])
	g.tiles.resize(g.width * g.height)
	g.tiles.fill(EMPTY)
	for r in rows.size():
		var line := String(rows[r])
		for c in mini(line.length(), g.width):
			var ch := line[c]
			if TILE_CHARS.has(ch):
				g.tiles[g._index(c, g.height - 1 - r)] = TILE_CHARS[ch]
				if TILE_CHARS[ch] == HIDDEN:
					g.hidden_cells.append(Vector2i(c, g.height - 1 - r))
			elif MARK_CHARS.has(ch):
				g.marks.append({"kind": MARK_CHARS[ch], "col": c, "row": r})
			else:
				g.errors.append("모르는 글자 '%s' (%d열 %d줄)" % [ch, c, r])
	return g


func is_valid() -> bool:
	return errors.is_empty()


func _index(cx: int, cy: int) -> int:
	return cy * width + cx


func tile_at(cx: int, cy: int) -> int:
	if cx < 0 or cx >= width:
		return SOLID
	if cy < 0 or cy >= height:
		return EMPTY
	return tiles[_index(cx, cy)]


## 몸을 막는 칸 종류(가시덤불 포함: 막고, 닿으면 아프다)
static func is_block_kind(t: int) -> bool:
	return t == SOLID or t == THORN or t == BELT_L or t == BELT_R or t == VINE


## 위에서 내려오면 발이 멈추는 칸 종류(가시덤불 윗면도 멈춘다. 설 수 있는 칸은 is_standable_top)
static func is_top_kind(t: int) -> bool:
	return is_block_kind(t) or t == ONEWAY or t == CLOUD


## 몸이 지나갈 수 없는 칸(사방 막힘). 가시덤불은 따로(is_hazard).
func is_solid(cx: int, cy: int) -> bool:
	var t := tile_at(cx, cy)
	return t == SOLID or t == BELT_L or t == BELT_R or t == VINE


## 위에서만 밟히는 얇은 발판
func is_oneway(cx: int, cy: int) -> bool:
	return tile_at(cx, cy) == ONEWAY


## 닿으면 다치는 칸(가시덤불)
func is_hazard(cx: int, cy: int) -> bool:
	return tile_at(cx, cy) == THORN


## 위에 설 수 있는 칸(단단한 땅이나 얇은 발판)
func is_standable_top(cx: int, cy: int) -> bool:
	var t := tile_at(cx, cy)
	return is_top_kind(t) and t != THORN


## 바람 구멍 칸인지
func is_wind(cx: int, cy: int) -> bool:
	return tile_at(cx, cy) == WIND


## 숨은 발판을 보이게(on: 얇은 발판) 또는 숨긴다(빈칸처럼). 등불 랜턴이 있으면 지역이 켠다.
func reveal_hidden(on: bool) -> void:
	for c in hidden_cells:
		tiles[_index(c.x, c.y)] = ONEWAY if on else HIDDEN


func hidden_revealed() -> bool:
	return not hidden_cells.is_empty() and tile_at(hidden_cells[0].x, hidden_cells[0].y) == ONEWAY


## 데이터 좌표 [열, 위에서부터 줄] → 모터 좌표(발 아래 가운데). 그 칸 바닥 가운데다.
func cell_to_feet(col: int, row: int) -> Vector2:
	return Vector2(col + 0.5, height - 1 - row)


## 모터 좌표 → 데이터 좌표 [열, 줄]
func feet_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), height - 1 - floori(p.y + 0.001))


## 칸 하나를 바꾼다(문지기가 길을 막는 기둥을 세웠다 걷을 때). 지도 밖이면 무시.
func set_tile(cx: int, cy: int, kind: int) -> void:
	if cx < 0 or cx >= width or cy < 0 or cy >= height:
		return
	tiles[_index(cx, cy)] = kind


## 같은 지도의 복사본(봇이 문지기 기둥 없는 지도로 길을 찾을 때)
func copy() -> StageGrid:
	var g := StageGrid.new()
	g.width = width
	g.height = height
	g.tiles = tiles.duplicate()
	g.marks = marks.duplicate(true)
	g.errors = errors.duplicate()
	g.hidden_cells = hidden_cells.duplicate()
	return g


## 종류별 칸 개수(그리기·검사용)
func count(kind: int) -> int:
	var n := 0
	for t in tiles:
		if t == kind:
			n += 1
	return n
