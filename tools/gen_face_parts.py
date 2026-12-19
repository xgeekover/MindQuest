#!/usr/bin/env python3
"""블록 캐릭터 얼굴 부품 그림 생성기 (그래픽 개편 V1, ADR-019).

얼굴 앞면에 겹쳐 붙이는 512x512 투명 PNG 부품을 만든다. 모든 부품은 같은 크기의 판에
같은 자리로 그려서 게임 셰이더(assets/shaders/block_face.gdshader)가 겹치기만 하면 된다.
4배 크기(2048)로 그린 뒤 줄여 가장자리가 매끄럽다(FHD 확대 화면에서도 계단이 없음).
눈·입 모양은 이 파일에서 새로 정한 도형이다(docs/visual/07 고유 디자인 지침).

부품
- eyes_<id>.png  : 눈 테두리·눈동자·반짝임(홍채 자리는 비움)
- iris_<id>.png  : 홍채 자리 흰색 가림판(게임에서 눈 색을 곱함). 감은 눈·점 눈은 없음
- brows_<id>.png : 눈썹(흰색 가림판, 게임에서 머리색을 어둡게 해서 곱함)
- mouth_<id>.png : 입
- blush.png, freckles.png : 켜고 끄는 겹
- lashes_<id>.png : 눈 모양별 속눈썹(켜고 끄는 겹)

사용: python3 tools/gen_face_parts.py [출력폴더]   (기본 assets/faces)
"""
import math
import sys
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
N = 512
W = N * S

INK = (34, 30, 46, 255)
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)
MOUTH = (150, 46, 60, 255)
TONGUE = (238, 120, 130, 255)
TEETH = (255, 255, 255, 255)
BLUSH = (255, 120, 135, 120)
FRECKLE = (170, 110, 80, 210)

EYE_X = (176, 336)
EYE_Y = 250
BROW_Y = 183
MOUTH_X, MOUTH_Y = 256, 352


def s(v):
    return int(round(v * S))


def box(cx, cy, rx, ry):
    return [s(cx - rx), s(cy - ry), s(cx + rx), s(cy + ry)]


def new():
    img = Image.new("RGBA", (W, W), CLEAR)
    return img, ImageDraw.Draw(img)


def done(img):
    return img.resize((N, N), Image.LANCZOS)


def _sparkles(d, cx, cy, big=False):
    k = 1.2 if big else 1.0
    d.ellipse(box(cx + 11 * k, cy - 17 * k, 9 * k, 9 * k), fill=WHITE)
    d.ellipse(box(cx - 11 * k, cy + 15 * k, 4.5 * k, 4.5 * k), fill=WHITE)


# ---------------------------------------------------------------- 눈
# 눈 모양 6종: round 둥근 눈 / big 큰 눈 / gentle 순한 눈(위 눈꺼풀이 평평) / dot 점 눈 / smile 웃는 감은 눈 / wink 한쪽 윙크
EYE_STYLES = ["round", "big", "gentle", "dot", "smile", "wink"]


def _open_eye(d, cx, cy, rx, ry, iris_r, pupil_r, lid=False, big=False):
    d.ellipse(box(cx, cy, rx, ry), fill=INK)
    d.ellipse(box(cx, cy + ry * 0.12, iris_r, iris_r * 1.15), fill=CLEAR)   # 홍채 자리
    d.ellipse(box(cx, cy + ry * 0.18, pupil_r, pupil_r * 1.15), fill=INK)
    if lid:
        # 순한 눈: 위쪽을 평평하게 덮는 눈꺼풀 선
        d.rectangle([s(cx - rx - 2), s(cy - ry - 2), s(cx + rx + 2), s(cy - ry * 0.35)], fill=CLEAR)
        d.rounded_rectangle([s(cx - rx - 3), s(cy - ry * 0.45), s(cx + rx + 3), s(cy - ry * 0.25)], radius=s(5), fill=INK)
    _sparkles(d, cx, cy + (ry * 0.2 if lid else 0), big)


def _iris(d, cx, cy, rx, ry, iris_r, lid=False):
    d.ellipse(box(cx, cy + ry * 0.12, iris_r, iris_r * 1.15), fill=WHITE)
    if lid:
        d.rectangle([s(cx - rx - 2), s(cy - ry - 2), s(cx + rx + 2), s(cy - ry * 0.35)], fill=CLEAR)


def _closed(d, cx, cy):
    d.arc([s(cx - 34), s(cy - 22), s(cx + 34), s(cy + 34)], 200, 340, fill=INK, width=s(11))


def eyes(style):
    img, d = new()
    iris_img, idr = new()
    has_iris = False
    for i, cx in enumerate(EYE_X):
        cy = EYE_Y
        st = style
        if style == "wink":
            st = "smile" if i == 1 else "round"
        if st == "round":
            _open_eye(d, cx, cy, 30, 40, 22, 11)
            _iris(idr, cx, cy, 30, 40, 22)
            has_iris = True
        elif st == "big":
            _open_eye(d, cx, cy, 37, 47, 29, 13, big=True)
            _iris(idr, cx, cy, 37, 47, 29)
            has_iris = True
        elif st == "gentle":
            _open_eye(d, cx, cy, 32, 38, 23, 11, lid=True)
            _iris(idr, cx, cy, 32, 38, 23, lid=True)
            has_iris = True
        elif st == "dot":
            d.ellipse(box(cx, cy + 4, 15, 19), fill=INK)
            d.ellipse(box(cx + 5, cy - 4, 4.5, 4.5), fill=WHITE)
        elif st == "smile":
            _closed(d, cx, cy)
    return done(img), (done(iris_img) if has_iris else None)


# ---------------------------------------------------------------- 눈썹 (흰 가림판)
BROW_STYLES = ["soft", "thin", "thick", "raised"]


def brows(style):
    img, d = new()
    for cx in EYE_X:
        side = -1 if cx < 256 else 1
        if style == "soft":
            d.rounded_rectangle([s(cx - 26), s(BROW_Y - 7), s(cx + 26), s(BROW_Y + 7)], radius=s(7), fill=WHITE)
        elif style == "thin":
            d.arc([s(cx - 30), s(BROW_Y - 6), s(cx + 30), s(BROW_Y + 30)], 205, 335, fill=WHITE, width=s(7))
        elif style == "thick":
            d.rounded_rectangle([s(cx - 30), s(BROW_Y - 11), s(cx + 30), s(BROW_Y + 10)], radius=s(10), fill=WHITE)
        elif style == "raised":
            # 높이 올라간 둥근 눈썹(놀라거나 궁금한 얼굴)
            d.arc([s(cx - 28), s(BROW_Y - 20), s(cx + 28), s(BROW_Y + 18)], 200, 340, fill=WHITE, width=s(9))
    return done(img)


# ---------------------------------------------------------------- 입
MOUTH_STYLES = ["smile", "open", "small", "grin", "oh", "side"]


def mouth(style):
    img, d = new()
    cx, cy = MOUTH_X, MOUTH_Y
    if style == "smile":
        d.arc([s(cx - 40), s(cy - 40), s(cx + 40), s(cy + 26)], 20, 160, fill=MOUTH, width=s(11))
    elif style == "open":
        d.chord([s(cx - 44), s(cy - 30), s(cx + 44), s(cy + 46)], 0, 180, fill=MOUTH)
        d.ellipse(box(cx, cy + 27, 22, 13), fill=TONGUE)
    elif style == "small":
        d.arc([s(cx - 22), s(cy - 20), s(cx + 22), s(cy + 16)], 20, 160, fill=MOUTH, width=s(9))
    elif style == "grin":
        d.chord([s(cx - 50), s(cy - 34), s(cx + 50), s(cy + 40)], 0, 180, fill=MOUTH)
        d.rectangle([s(cx - 40), s(cy + 2), s(cx + 40), s(cy + 14)], fill=TEETH)
        d.chord([s(cx - 50), s(cy - 34), s(cx + 50), s(cy + 40)], 0, 180, outline=MOUTH, width=s(6))
    elif style == "oh":
        d.ellipse(box(cx, cy + 10, 17, 20), fill=MOUTH)
        d.ellipse(box(cx, cy + 18, 9, 8), fill=TONGUE)
    elif style == "side":
        # 한쪽으로 올라간 미소
        pts = []
        for k in range(21):
            t = k / 20.0
            x = cx - 36 + 72 * t
            y = cy + 8 * math.sin(math.pi * t) - 14 * t * t
            pts.append((s(x), s(y)))
        d.line(pts, fill=MOUTH, width=s(10), joint="curve")
        for p in (pts[0], pts[-1]):
            d.ellipse([p[0] - s(5), p[1] - s(5), p[0] + s(5), p[1] + s(5)], fill=MOUTH)
    return done(img)


# ---------------------------------------------------------------- 켜고 끄는 겹
def blush():
    img, d = new()
    for cx in (136, 376):
        d.ellipse(box(cx, 318, 38, 18), fill=BLUSH)
    return done(img)


def freckles():
    img, d = new()
    for (x, y) in ((120, 290), (140, 304), (156, 288), (356, 288), (372, 304), (392, 290)):
        d.ellipse(box(x, y, 5, 5), fill=FRECKLE)
    return done(img)


def _rim_lashes(d, cx, side, rx, ry, cy=EYE_Y):
    for ang in (30, 52, 74):
        a = math.radians(ang)
        x0 = cx + side * math.cos(a) * (rx + 2)
        y0 = cy - math.sin(a) * (ry + 2)
        x1 = cx + side * math.cos(a) * (rx + 17)
        y1 = cy - math.sin(a) * (ry + 15)
        d.line([s(x0), s(y0), s(x1), s(y1)], fill=INK, width=s(8))
        d.ellipse(box(x1, y1, 4, 4), fill=INK)


def _closed_lashes(d, cx, side):
    # 감은 눈 호의 바깥 끝에서 바깥 아래로 짧게 두 개
    ex = cx + side * 32
    ey = EYE_Y - 3
    for (dx, dy) in ((14, 2), (12, 13)):
        d.line([s(ex), s(ey), s(ex + side * dx), s(ey + dy)], fill=INK, width=s(8))
        d.ellipse(box(ex + side * dx, ey + dy, 4, 4), fill=INK)


RIMS = {"round": (30, 40), "big": (37, 47), "gentle": (32, 16), "dot": (15, 21)}


def lashes(style):
    """눈 모양마다 테두리 바깥에서 시작하는 속눈썹(눈 안쪽에 겹치지 않음)."""
    img, d = new()
    for i, cx in enumerate(EYE_X):
        side = -1 if cx < 256 else 1
        st = style
        if style == "wink":
            st = "smile" if i == 1 else "round"
        if st == "smile":
            _closed_lashes(d, cx, side)
        else:
            rx, ry = RIMS[st]
            _rim_lashes(d, cx, side, rx, ry, EYE_Y + (4 if st == "dot" else 0))
    return done(img)


# ---------------------------------------------------------------- 고르기 버튼 그림(V2 꾸미기 화면)
ICON_BOX = {"eyes": (96, 168, 416, 320), "brows": (110, 140, 402, 222), "mouth": (176, 300, 336, 410)}
ICON_IRIS = (110, 78, 52, 255)
ICON_BROW = (74, 52, 40, 255)


def _tint(img, rgba):
    r, g, b, a = img.split()
    tr, tg, tb = rgba[0] / 255.0, rgba[1] / 255.0, rgba[2] / 255.0
    return Image.merge("RGBA", (r.point(lambda v: int(v * tr)), g.point(lambda v: int(v * tg)),
                                b.point(lambda v: int(v * tb)), a))


def icons(out: Path):
    """눈·눈썹·입 고르기 버튼에 쓰는 작은 그림. 부품 그림을 잘라 홍채·눈썹 색을 입힌다."""
    d = out / "icons"
    d.mkdir(parents=True, exist_ok=True)
    n = 0
    for st in EYE_STYLES:
        e, ir = eyes(st)
        base = Image.new("RGBA", (N, N), CLEAR)
        if ir is not None:
            base = Image.alpha_composite(base, _tint(ir, ICON_IRIS))
        base = Image.alpha_composite(base, e)
        base.crop(ICON_BOX["eyes"]).save(d / f"eyes_{st}.png", optimize=True)
        n += 1
    for st in BROW_STYLES:
        _tint(brows(st), ICON_BROW).crop(ICON_BOX["brows"]).save(d / f"brows_{st}.png", optimize=True)
        n += 1
    for st in MOUTH_STYLES:
        mouth(st).crop(ICON_BOX["mouth"]).save(d / f"mouth_{st}.png", optimize=True)
        n += 1
    return n


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/faces")
    out.mkdir(parents=True, exist_ok=True)
    written = []
    for st in EYE_STYLES:
        e, ir = eyes(st)
        e.save(out / f"eyes_{st}.png", optimize=True)
        written.append(f"eyes_{st}.png")
        if ir is not None:
            ir.save(out / f"iris_{st}.png", optimize=True)
            written.append(f"iris_{st}.png")
    for st in BROW_STYLES:
        brows(st).save(out / f"brows_{st}.png", optimize=True)
        written.append(f"brows_{st}.png")
    for st in MOUTH_STYLES:
        mouth(st).save(out / f"mouth_{st}.png", optimize=True)
        written.append(f"mouth_{st}.png")
    blush().save(out / "blush.png", optimize=True)
    freckles().save(out / "freckles.png", optimize=True)
    written += ["blush.png", "freckles.png"]
    for st in EYE_STYLES:
        lashes(st).save(out / f"lashes_{st}.png", optimize=True)
        written.append(f"lashes_{st}.png")
    n_icons = icons(out)
    print("wrote", len(written), "files and", n_icons, "icons to", out)


if __name__ == "__main__":
    main()
