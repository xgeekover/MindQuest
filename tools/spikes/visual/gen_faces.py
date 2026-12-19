#!/usr/bin/env python3
"""V0 시안용 얼굴 그림 생성기 (고해상도 블록 캐릭터 설계 근거).

얼굴 앞면에 붙일 512x512 투명 PNG를 만든다. 4배 크기(2048)로 그린 뒤 줄여서
가장자리가 매끄럽다(FHD 확대 화면에서도 계단이 보이지 않게).
다른 게임의 얼굴 그림을 따라 하지 않는다: 눈·입 모양은 이 파일에서 새로 정한 도형이다.

사용: python3 gen_faces.py <출력폴더>
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

S = 4            # 확대 배율
N = 512          # 최종 크기
W = N * S

INK = (34, 30, 46, 255)
WHITE = (255, 255, 255, 255)
MOUTH = (150, 46, 60, 255)
TONGUE = (238, 120, 130, 255)
BLUSH = (255, 120, 135, 110)


def _s(v):
    return int(v * S)


def eyes(d: ImageDraw.ImageDraw, style: str, iris, lashes: bool):
    for cx in (176, 336):
        cy = 250
        if style == "smile":
            # 감은 눈: 위로 볼록한 호
            d.arc([_s(cx - 34), _s(cy - 22), _s(cx + 34), _s(cy + 34)], 200, 340, fill=INK, width=_s(11))
        else:
            rx, ry = (30, 40) if style == "round" else (36, 46)
            d.ellipse([_s(cx - rx), _s(cy - ry), _s(cx + rx), _s(cy + ry)], fill=INK)
            if style == "sparkle":
                d.ellipse([_s(cx - rx + 9), _s(cy - ry + 14), _s(cx + rx - 9), _s(cy + ry - 4)], fill=iris)
                d.ellipse([_s(cx - 12), _s(cy - 4), _s(cx + 12), _s(cy + 20)], fill=INK)
            # 반짝임 두 개
            d.ellipse([_s(cx + 4), _s(cy - 26), _s(cx + 20), _s(cy - 10)], fill=WHITE)
            d.ellipse([_s(cx - 16), _s(cy + 12), _s(cx - 8), _s(cy + 20)], fill=WHITE)
        if lashes:
            side = -1 if cx < 256 else 1
            ox = cx + side * 26
            for k, (dx, dy) in enumerate(((10, -14), (16, -2), (14, 10))):
                d.line([_s(ox), _s(cy - 30 + k * 10), _s(ox + side * dx), _s(cy - 30 + k * 10 + dy - 8)],
                       fill=INK, width=_s(8))
        # 눈썹: 둥근 끝의 짧은 막대
        bx = cx
        d.rounded_rectangle([_s(bx - 26), _s(176), _s(bx + 26), _s(190)], radius=_s(7), fill=INK)


def mouth(d: ImageDraw.ImageDraw, style: str):
    cx, cy = 256, 352
    if style == "open":
        d.chord([_s(cx - 44), _s(cy - 30), _s(cx + 44), _s(cy + 46)], 0, 180, fill=MOUTH)
        d.ellipse([_s(cx - 22), _s(cy + 14), _s(cx + 22), _s(cy + 40)], fill=TONGUE)
    elif style == "small":
        d.arc([_s(cx - 22), _s(cy - 20), _s(cx + 22), _s(cy + 16)], 20, 160, fill=MOUTH, width=_s(9))
    else:
        d.arc([_s(cx - 40), _s(cy - 40), _s(cx + 40), _s(cy + 26)], 20, 160, fill=MOUTH, width=_s(11))


def face(eye_style="round", mouth_style="smile", lashes=False, freckles=False, iris=(90, 150, 230, 255)):
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    over = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    for cx in (136, 376):
        od.ellipse([_s(cx - 38), _s(300), _s(cx + 38), _s(336)], fill=BLUSH)
    img = Image.alpha_composite(img, over)
    d = ImageDraw.Draw(img)
    eyes(d, eye_style, iris, lashes)
    mouth(d, mouth_style)
    if freckles:
        for (x, y) in ((120, 286), (140, 300), (156, 284), (356, 284), (372, 300), (392, 286)):
            d.ellipse([_s(x - 5), _s(y - 5), _s(x + 5), _s(y + 5)], fill=(170, 110, 80, 200))
    return img.resize((N, N), Image.LANCZOS)


VARIANTS = {
    "face_a": dict(eye_style="round", mouth_style="smile"),
    "face_b": dict(eye_style="sparkle", mouth_style="open", lashes=True, iris=(120, 90, 200, 255)),
    "face_c": dict(eye_style="smile", mouth_style="open", lashes=True),
    "face_d": dict(eye_style="round", mouth_style="small", lashes=True, freckles=True),
    "face_e": dict(eye_style="sparkle", mouth_style="smile", iris=(70, 160, 110, 255)),
}

if __name__ == "__main__":
    out = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    out.mkdir(parents=True, exist_ok=True)
    for name, kw in VARIANTS.items():
        face(**kw).save(out / f"{name}.png")
        print("wrote", out / f"{name}.png")
