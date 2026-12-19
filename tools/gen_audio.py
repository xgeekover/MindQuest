#!/usr/bin/env python3
"""MIND QUEST 소리 파일 생성기(절차 합성, 외부 음원·라이선스 없음).

python3 tools/gen_audio.py  ->  assets/audio/town.wav, study.wav (22,050Hz, 16bit, 모노)
python3 tools/gen_audio.py --legacy-sfx  ->  2.2.0까지 쓰던 효과음도 다시 만든다(되돌릴 때만)
같은 입력이면 항상 같은 파일이 나온다(난수 씨앗 고정).
W1(2026-12-19)부터 효과음과 장면별 배경음악은 tools/gen_music.py가 만든다(OD-W12, ADR-021).
town.wav·study.wav는 2.2.0까지의 배경음으로 지우지 않고 남겨 둔다.
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")


def note(n):
    """MIDI 번호 -> 주파수"""
    return 440.0 * 2 ** ((n - 69) / 12)


def env(i, n, a=0.01, r=0.1):
    t = i / SR
    dur = n / SR
    e = 1.0
    if t < a:
        e = t / a
    if t > dur - r:
        e = min(e, max(0.0, (dur - t) / r))
    return e


def tone(freq, dur, vol=0.5, kind="sine", a=0.005, r=0.08, slide=0.0):
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        f = freq + slide * (i / n)
        ph += 2 * math.pi * f / SR
        if kind == "sine":
            s = math.sin(ph)
        elif kind == "tri":
            s = 2 / math.pi * math.asin(math.sin(ph))
        elif kind == "square":
            s = 0.6 if math.sin(ph) >= 0 else -0.6
        else:  # bell: 배음 섞기
            s = math.sin(ph) * 0.7 + math.sin(ph * 2.01) * 0.2 + math.sin(ph * 3.0) * 0.1
        out.append(s * vol * env(i, n, a, r))
    return out


def silence(dur):
    return [0.0] * int(SR * dur)


def mix(dst, src, at=0.0):
    off = int(SR * at)
    need = off + len(src)
    if len(dst) < need:
        dst.extend([0.0] * (need - len(dst)))
    for i, s in enumerate(src):
        dst[off + i] += s
    return dst


def noise(dur, vol=0.2, seed=1, decay=30.0):
    rnd = random.Random(seed)
    n = int(SR * dur)
    return [(rnd.random() * 2 - 1) * vol * math.exp(-decay * i / SR) for i in range(n)]


def write(name, samples, peak=0.8):
    m = max(1e-6, max(abs(s) for s in samples))
    k = min(1.0, peak / m)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * k)) * 32767)) for s in samples))
    return path


def seq(notes, step, kind="bell", vol=0.4, length=None):
    buf = []
    for idx, n in enumerate(notes):
        if n is None:
            continue
        mix(buf, tone(note(n), length or step * 0.95, vol, kind), idx * step)
    return buf


def sfx():
    write("click", tone(880, 0.05, 0.5, "tri", 0.001, 0.03))
    write("pop", tone(520, 0.09, 0.5, "sine", 0.002, 0.06, slide=380))
    write("correct", seq([72, 76, 79, 84], 0.08, "bell", 0.45, 0.22))
    write("wrong", seq([64, 62], 0.14, "tri", 0.35, 0.2))  # 부드럽게 내려가는 두 음(벌주는 느낌 없게)
    write("coin", mix(tone(note(88), 0.08, 0.35, "square", 0.001, 0.05), tone(note(93), 0.25, 0.35, "square", 0.001, 0.2), 0.07))
    write("levelup", seq([67, 72, 76, 79, 84, 88], 0.09, "bell", 0.4, 0.35))
    write("achievement", mix(seq([76, 79, 84], 0.11, "bell", 0.4, 0.4), tone(note(88), 0.7, 0.3, "bell", 0.01, 0.5), 0.33))
    write("restore", mix(seq([60, 64, 67, 72, 76, 79], 0.12, "sine", 0.35, 0.6), noise(0.9, 0.06, 3, 4.0)))
    write("open", tone(330, 0.16, 0.4, "sine", 0.005, 0.1, slide=330))
    write("close", tone(660, 0.14, 0.35, "sine", 0.005, 0.1, slide=-300))
    write("step", noise(0.06, 0.35, 5, 60.0), 0.35)


def music(name, chords, melody_seed, bpm, kind_lead, bars=16):
    """화음 진행 + 펜타토닉 멜로디. 마지막과 처음이 이어지도록 같은 화음으로 끝낸다."""
    beat = 60.0 / bpm
    rnd = random.Random(melody_seed)
    buf = []
    pent = [0, 2, 4, 7, 9]
    for bar in range(bars):
        root = chords[bar % len(chords)]
        t0 = bar * 4 * beat
        # 패드(화음)
        for iv in (0, 4, 7):
            mix(buf, tone(note(root + iv), 4 * beat, 0.09, "sine", 0.3, 0.5), t0)
        # 베이스
        mix(buf, tone(note(root - 12), 2 * beat, 0.2, "tri", 0.01, 0.2), t0)
        mix(buf, tone(note(root - 5), 2 * beat, 0.16, "tri", 0.01, 0.2), t0 + 2 * beat)
        # 멜로디(8분음표, 쉬는 박 포함)
        for k in range(8):
            if rnd.random() < 0.3:
                continue
            p = 72 + pent[rnd.randrange(5)] + (12 if rnd.random() < 0.15 else 0)
            mix(buf, tone(note(p), beat * 0.45, 0.16, kind_lead, 0.005, 0.12), t0 + k * beat / 2)
    total = int(SR * bars * 4 * beat)
    buf = buf[:total] + [0.0] * max(0, total - len(buf))
    write(name, buf, 0.6)


if __name__ == "__main__":
    import sys
    os.makedirs(OUT, exist_ok=True)
    if "--legacy-sfx" in sys.argv:
        sfx()
    music("town", [60, 67, 69, 65], 21, 96, "bell")
    music("study", [62, 65, 60, 67], 42, 76, "sine")
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".wav"):
            print(f, os.path.getsize(os.path.join(OUT, f)))
