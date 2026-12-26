#!/usr/bin/env python3
"""MIND QUEST 배경음악·효과음 생성기 (W1, ADR-021). 외부 음원·샘플 없이 수학으로만 만든다.

python3 tools/gen_music.py            -> assets/audio/music/*.wav (ffmpeg가 있으면 .ogg도) + 효과음 assets/audio/*.wav
python3 tools/gen_music.py --no-sfx   -> 배경음악만
python3 tools/gen_music.py --sfx-only -> 효과음만
python3 tools/gen_music.py --only=snow --no-sfx -> 그 곡만(다른 곡 파일은 그대로)

- 분위기(Joon 2026-12-19 OD-W10): 탐험·보스 = B 마림바·우쿨렐레, 처음·마을·퀴즈·짓기 = C 칼림바·플루트.
- 레트로(네모파·8비트) 소리 없음. 부드러운 배음 합성 + 잔향.
- 곡은 끝과 처음이 끊김 없이 이어진다: 넘친 꼬리를 앞으로 접고, 잔향도 곡 길이로 둥글게 감는다.
- 같은 입력이면 항상 같은 파일(난수 씨앗 고정). numpy 필요.
"""
import os
import shutil
import subprocess
import sys
import wave

import numpy as np

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT_MUSIC = os.path.join(ROOT, "assets", "audio", "music")
OUT_SFX = os.path.join(ROOT, "assets", "audio")


def rng_for(seed):
    return np.random.default_rng(seed)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def t_axis(dur, sr=SR):
    return np.arange(max(1, int(dur * sr))) / sr


def env_ar(n, a, r, sr=SR):
    e = np.ones(n)
    na = min(n, max(1, int(a * sr)))
    nr = min(n, max(1, int(r * sr)))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


# ---------------- 악기 ----------------
class Inst:
    def __init__(self, seed):
        self.rng = rng_for(seed)

    def marimba(self, f, dur, vel=0.6, sr=SR):
        t = t_axis(1.3, sr)
        d = 3.0 + f / 260
        y = (np.sin(2 * np.pi * f * t) * np.exp(-t * d)
             + 0.16 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t * d * 3)
             + 0.035 * np.sin(2 * np.pi * f * 9.9 * t) * np.exp(-t * d * 6))
        click = self.rng.normal(0, 1, len(t)) * np.exp(-t * 320) * 0.015
        return (y + click) * env_ar(len(t), 0.003, 0.05, sr) * vel

    def kalimba(self, f, dur, vel=0.55, sr=SR):
        t = t_axis(1.9, sr)
        y = (np.sin(2 * np.pi * f * t) * np.exp(-t * 2.1)
             + 0.2 * np.sin(2 * np.pi * f * 5.95 * t) * np.exp(-t * 9)
             + 0.06 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t * 4))
        return y * env_ar(len(t), 0.003, 0.08, sr) * vel

    def pluck(self, f, dur, vel=0.4, sr=SR):
        t = t_axis(1.4, sr)
        y = np.zeros_like(t)
        for k in range(1, 10):
            if f * k > 8000:
                break
            y += (1.0 / k ** 1.3) * np.sin(2 * np.pi * f * k * t + k) * np.exp(-t * (2.2 + 1.3 * k))
        return y * env_ar(len(t), 0.004, 0.1, sr) * vel

    def flute(self, f, dur, vel=0.4, sr=SR):
        t = t_axis(dur + 0.3, sr)
        vib = 1 + 0.004 * np.sin(2 * np.pi * 5.0 * t) * np.clip(t / 0.5, 0, 1)
        ph = 2 * np.pi * f * np.cumsum(vib) / sr
        y = np.sin(ph) + 0.12 * np.sin(2 * ph) + 0.04 * np.sin(3 * ph)
        breath = np.convolve(self.rng.normal(0, 1, len(t)), np.ones(40) / 40, mode="same") * 0.03
        a = min(0.08, dur * 0.3)
        return (y + breath) * env_ar(len(t), a, 0.25, sr) * vel

    def pad(self, freqs, dur, vel=0.18):
        t = t_axis(dur + 1.5)
        y = np.zeros_like(t)
        for f in freqs:
            for det in (-0.004, 0.0, 0.004):
                for k in range(1, 6):
                    y += (1.0 / k ** 2.2) * np.sin(2 * np.pi * f * (1 + det) * k * t + self.rng.uniform(0, 6))
        y /= max(1, len(freqs)) * 3
        return y * env_ar(len(t), 1.2, 1.5) * vel

    def bass(self, f, dur, vel=0.5):
        t = t_axis(dur + 0.4)
        y = np.sin(2 * np.pi * f * t) + 0.15 * np.sin(4 * np.pi * f * t)
        return y * env_ar(len(t), 0.02, 0.3) * np.exp(-t * 0.8) * vel

    def shaker(self, dur, vel=0.015):
        t = t_axis(dur)
        n = self.rng.normal(0, 1, len(t))
        n = n - np.convolve(n, np.ones(6) / 6, mode="same")
        n = np.convolve(n, np.ones(3) / 3, mode="same")
        return n * np.exp(-t * 40) * vel

    def soft_drum(self, dur=0.4, vel=0.3):
        # 부드러운 북(나무통 느낌): 내려가는 낮은 사인
        t = t_axis(dur)
        f = 90 + 60 * np.exp(-t * 30)
        ph = 2 * np.pi * np.cumsum(f) / SR
        return np.sin(ph) * np.exp(-t * 9) * vel

    def wind(self, dur, vel=0.04):
        n = self.rng.normal(0, 1, int(dur * SR))
        k = 400
        n = np.convolve(n, np.ones(k) / k, mode="same") * 12
        t = t_axis(dur)
        return n * (0.6 + 0.4 * np.sin(2 * np.pi * 0.07 * t)) * vel

    def bird(self, vel=0.02):
        t = t_axis(0.18)
        f = 2600 + 900 * np.sin(np.pi * t / 0.18)
        ph = 2 * np.pi * np.cumsum(f) / SR
        return np.sin(ph) * np.sin(np.pi * t / 0.18) ** 2 * vel


# ---------------- 화음·선율 ----------------
PENTA = [0, 2, 4, 7, 9]
CHORD = {"maj": [0, 4, 7], "min": [0, 3, 7], "maj7": [0, 4, 7, 11], "min7": [0, 3, 7, 10],
         "sus2": [0, 2, 7], "add9": [0, 4, 7, 14], "dom7": [0, 4, 7, 10], "sus4": [0, 5, 7]}


def chord_notes(root, kind):
    return [root + i for i in CHORD[kind]]


def scale_pitches(key, lo, hi, scale):
    return [m for m in range(lo, hi + 1) if (m - key) % 12 in scale]


def phrase(key, chords, beats, rhythm_bank, seed, lo, hi, scale=PENTA, cadence=True):
    """8마디 악절: 동기 A(2마디) → A를 다음 화음으로 옮김 → B(2마디) → 끝맺음. 아이 음악은 되풀이가 많을수록 편하다."""
    rng = rng_for(seed)
    pitches = scale_pitches(key, lo, hi, scale)

    def nearest(m):
        return min(pitches, key=lambda p: abs(p - m))

    def pcs(ch):
        return [x % 12 for x in chord_notes(*ch)]

    def make_bar(ch, cur, rhythm):
        notes, pos = [], 0.0
        for d in rhythm:
            if d < 0:
                pos += -d
                continue
            if pos == 0 or abs(pos - beats / 2) < 1e-6:
                cand = [p for p in pitches if p % 12 in pcs(ch)] or pitches
                cur = min(cand, key=lambda p: abs(p - cur) + (4.5 if p == cur else 0) + (2 if abs(p - cur) > 7 else 0) + rng.uniform(0, 2))
            else:
                i = pitches.index(nearest(cur))
                step = rng.choice([-1, 1, -2, 2, 0], p=[0.38, 0.38, 0.1, 0.1, 0.04])
                j = i + step
                if j < 0 or j >= len(pitches):
                    j = i - step
                cur = pitches[int(np.clip(j, 0, len(pitches) - 1))]
            notes.append((pos, d, cur))
            pos += d
        return notes, cur

    def shift(notes, ch):
        if not notes:
            return notes
        cand = [p for p in pitches if p % 12 in pcs(ch)] or pitches
        target = min(cand, key=lambda p: abs(p - notes[0][2]))
        return [(pos, d, nearest(m + target - notes[0][2])) for pos, d, m in notes]

    ra = [rhythm_bank[rng.integers(len(rhythm_bank))] for _ in range(2)]
    rb = [rhythm_bank[rng.integers(len(rhythm_bank))] for _ in range(2)]
    cur = nearest(key + 7)
    a0, cur = make_bar(chords[0], cur, ra[0])
    a1, cur = make_bar(chords[1], cur, ra[1])
    a2 = shift(a0, chords[2])
    a3 = shift(a1, chords[3])
    cur = a3[-1][2] if a3 else cur
    b4, cur = make_bar(chords[4], cur, rb[0])
    b5, cur = make_bar(chords[5], cur, rb[1])
    b6, cur = make_bar(chords[6], cur, ra[0])
    if cadence:
        tonic = nearest(key + 12) if key + 12 <= hi else nearest(key)
        b7 = [(0.0, beats * 0.75, tonic)]
    else:
        b7, cur = make_bar(chords[7], cur, ra[1])
    return [a0, a1, a2, a3, b4, b5, b6, b7]


# ---------------- 곡 ----------------
# 형식: 구역 이름 줄. 구역마다 8마디 화음과 선율 씨앗. 같은 이름은 같은 선율(되풀이).
SONGS = {
    "title": dict(mood="C", key=67, bpm=84, beats=4, form="AABA", rms=-21, comp_step=1.0,
                  sections={"A": ([(67, "maj"), (62, "maj"), (64, "min"), (60, "maj"), (67, "maj"), (59, "min"), (60, "maj"), (62, "sus4")], 5),
                            "B": ([(60, "maj7"), (62, "maj"), (59, "min7"), (64, "min"), (60, "maj7"), (62, "maj"), (60, "maj"), (62, "sus2")], 6)},
                  rhythm=[[2, 1, 1], [1, 1, 2], [3, 1], [1.5, 0.5, 2]]),
    "town": dict(mood="C", key=65, bpm=92, beats=4, form="AABAB", rms=-20, comp_step=0.5,
                 sections={"A": ([(65, "maj"), (60, "maj"), (62, "min"), (58, "maj"), (65, "maj"), (57, "min"), (58, "maj"), (60, "sus2")], 11),
                           "B": ([(58, "maj7"), (60, "maj"), (57, "min7"), (62, "min"), (58, "maj7"), (60, "maj"), (62, "min7"), (60, "sus4")], 12)},
                 rhythm=[[1, 0.5, 0.5, 1, 1], [0.5, 0.5, 1, 0.5, 0.5, 1], [1.5, 0.5, 1, 1], [1, 1, 2]]),
    "explore": dict(mood="B", key=62, bpm=100, beats=4, form="AABAC", rms=-20, comp_step=0.5,
                    sections={"A": ([(62, "add9"), (64, "maj"), (62, "add9"), (67, "maj7"), (59, "min7"), (64, "maj"), (67, "maj7"), (69, "sus2")], 23),
                              "B": ([(67, "maj7"), (69, "maj"), (66, "min7"), (71, "min"), (67, "maj7"), (69, "maj"), (64, "min7"), (69, "sus4")], 24),
                              "C": ([(59, "min7"), (67, "maj7"), (62, "add9"), (69, "maj"), (59, "min7"), (67, "maj7"), (64, "min7"), (69, "sus2")], 25)},
                    rhythm=[[0.5, 0.5, 1, 1, 1], [1.5, 0.5, 0.5, 0.5, 1], [0.5, 1, 0.5, 2], [1, 0.5, 0.5, 2]]),
    "quiz": dict(mood="C", key=60, bpm=72, beats=4, form="AABB", rms=-23, comp_step=1.0, sparse=True,
                 sections={"A": ([(60, "maj7"), (65, "maj7"), (57, "min7"), (67, "sus2"), (60, "maj7"), (65, "maj7"), (62, "min7"), (67, "sus2")], 31),
                           "B": ([(65, "maj7"), (64, "min7"), (62, "min7"), (67, "sus4"), (65, "maj7"), (64, "min7"), (62, "min7"), (67, "sus2")], 32)},
                 rhythm=[[2, -1, 1], [3, -1], [1, 1, -2], [2, 2]]),
    "boss": dict(mood="B", key=64, bpm=108, beats=4, form="AABABA", rms=-19, comp_step=0.5, drum=True,
                 scale=[0, 2, 3, 7, 10],
                 sections={"A": ([(64, "min"), (60, "maj"), (67, "maj"), (62, "maj"), (64, "min"), (60, "maj"), (62, "maj"), (59, "sus4")], 51),
                           "B": ([(60, "maj7"), (62, "maj"), (67, "maj"), (64, "min7"), (60, "maj7"), (62, "maj"), (59, "min"), (59, "sus4")], 52)},
                 rhythm=[[0.5, 0.5, 0.5, 0.5, 1, 1], [1, 0.5, 0.5, 1, 1], [0.5, 0.5, 1, 2], [1, 1, 0.5, 0.5, 1]]),
    # S2 눈꽃 마을: 칼림바·플루트, 3박 왈츠, 포근한 겨울 저녁(새로 지은 곡)
    "snow": dict(mood="C", key=64, bpm=88, beats=3, form="AABA", rms=-21, comp_step=1.0,
                 sections={"A": ([(64, "maj7"), (61, "min7"), (57, "maj7"), (59, "sus4"), (64, "maj7"), (61, "min7"), (57, "maj7"), (59, "sus2")], 61),
                           "B": ([(57, "maj7"), (59, "maj"), (56, "min7"), (61, "min"), (57, "maj7"), (59, "maj"), (61, "min7"), (59, "sus4")], 62)},
                 rhythm=[[1, 1, 1], [2, 1], [1, 2], [1.5, 0.5, 1]]),
    # S5 눈꽃 축제: 마림바·우쿨렐레, 4박, 밝고 들뜬 축제 곡(새로 지은 곡). 축제가 열린 눈꽃 마을에서만 들린다.
    "snow_festival": dict(mood="B", key=67, bpm=112, beats=4, form="AABAB", rms=-20, comp_step=0.5,
                          sections={"A": ([(67, "maj"), (64, "min"), (60, "maj"), (62, "maj"), (67, "maj"), (59, "min7"), (60, "maj7"), (62, "sus4")], 71),
                                    "B": ([(60, "maj"), (62, "maj"), (59, "min"), (64, "min7"), (60, "maj"), (62, "maj"), (67, "add9"), (62, "sus2")], 72)},
                          rhythm=[[1, 0.5, 0.5, 1, 1], [0.5, 0.5, 1, 1, 1], [1.5, 0.5, 1, 1], [1, 1, 2]]),
    # D2 사막 마을: 손북·마림바, 4박, 느긋한 한낮 오아시스(새로 지은 곡)
    "desert": dict(mood="B", key=62, bpm=96, beats=4, form="AABA", rms=-21, comp_step=0.5, drum=True,
                   scale=[0, 2, 4, 7, 9],
                   sections={"A": ([(62, "sus2"), (60, "maj"), (62, "sus2"), (57, "min7"), (62, "sus2"), (60, "maj"), (55, "maj7"), (57, "sus4")], 81),
                             "B": ([(55, "maj7"), (57, "min7"), (60, "maj"), (62, "sus2"), (55, "maj7"), (57, "min7"), (60, "add9"), (57, "sus4")], 82)},
                   rhythm=[[1, 0.5, 0.5, 2], [0.5, 0.5, 1, 1, 1], [1.5, 0.5, 2], [1, 1, 1, 1]]),
    # D4 오아시스 축제: 밝은 손북과 피리 소리, 4박 춤곡(새로 지은 곡). 축제가 열린 사막 마을에서만 들린다.
    "desert_festival": dict(mood="B", key=65, bpm=116, beats=4, form="AABAB", rms=-20, comp_step=0.5, drum=True,
                            sections={"A": ([(65, "maj"), (62, "min"), (60, "maj"), (65, "add9"), (65, "maj"), (58, "maj7"), (60, "maj"), (60, "sus4")], 91),
                                      "B": ([(58, "maj7"), (60, "maj"), (57, "min7"), (62, "min"), (58, "maj7"), (60, "maj"), (65, "add9"), (60, "sus2")], 92)},
                            rhythm=[[0.5, 0.5, 1, 0.5, 0.5, 1], [1, 0.5, 0.5, 1, 1], [0.5, 0.5, 0.5, 0.5, 2], [1, 1, 2]]),
    # C2 구름 마을: 둥실 뜨는 3박, 맑은 높은 음(새로 지은 곡)
    "cloud": dict(mood="C", key=69, bpm=84, beats=3, form="AABA", rms=-21, comp_step=1.0,
                  sections={"A": ([(69, "maj7"), (66, "min7"), (62, "maj7"), (64, "sus2"), (69, "maj7"), (61, "min7"), (62, "add9"), (64, "sus4")], 101),
                            "B": ([(62, "maj7"), (64, "maj"), (61, "min7"), (66, "min"), (62, "maj7"), (64, "maj"), (66, "min7"), (64, "sus2")], 102)},
                  rhythm=[[2, 1], [1, 1, 1], [1.5, 0.5, 1], [3]]),
    # C4 무지개 축제: 밝은 4박 행진곡(새로 지은 곡). 축제가 열린 구름 마을에서만 들린다.
    "cloud_festival": dict(mood="B", key=67, bpm=120, beats=4, form="AABAB", rms=-20, comp_step=0.5,
                           sections={"A": ([(67, "add9"), (64, "min7"), (60, "maj7"), (62, "maj"), (67, "add9"), (59, "min7"), (60, "maj"), (62, "sus4")], 111),
                                     "B": ([(60, "maj7"), (62, "maj"), (64, "min7"), (59, "min"), (60, "maj7"), (62, "maj"), (67, "maj"), (62, "sus2")], 112)},
                           rhythm=[[1, 0.5, 0.5, 1, 1], [0.5, 0.5, 0.5, 0.5, 2], [1, 1, 0.5, 0.5, 1], [2, 1, 1]]),
    # O2 바닷속 마을: 물결처럼 흔들리는 느린 3박, 낮은 칼림바(새로 지은 곡)
    "sea": dict(mood="C", key=62, bpm=76, beats=3, form="AABA", rms=-21, comp_step=1.0,
                sections={"A": ([(62, "maj7"), (59, "min7"), (55, "maj7"), (57, "sus2"), (62, "maj7"), (54, "min7"), (55, "add9"), (57, "sus4")], 121),
                          "B": ([(55, "maj7"), (57, "maj"), (54, "min7"), (59, "min"), (55, "maj7"), (57, "maj"), (59, "min7"), (57, "sus2")], 122)},
                rhythm=[[2, 1], [1.5, 1.5], [1, 1, 1], [3]]),
    # O4 진주 축제: 통통 튀는 4박 춤곡(새로 지은 곡). 축제가 열린 바닷속 마을에서만 들린다.
    "sea_festival": dict(mood="B", key=64, bpm=118, beats=4, form="AABAB", rms=-20, comp_step=0.5,
                         sections={"A": ([(64, "add9"), (61, "min7"), (57, "maj7"), (59, "maj"), (64, "add9"), (56, "min7"), (57, "maj"), (59, "sus4")], 131),
                                   "B": ([(57, "maj7"), (59, "maj"), (61, "min7"), (56, "min"), (57, "maj7"), (59, "maj"), (64, "maj"), (59, "sus2")], 132)},
                         rhythm=[[0.5, 0.5, 1, 1, 1], [1, 0.5, 0.5, 2], [0.5, 0.5, 0.5, 0.5, 1, 1], [1, 1, 2]]),
    # J2 쥐라기 마을: 쿵쿵 걷는 듯한 느긋한 4박, 나무 마림바(새로 지은 곡)
    "dino": dict(mood="B", key=60, bpm=88, beats=4, form="AABA", rms=-21, comp_step=1.0,
                 sections={"A": ([(60, "maj"), (57, "min7"), (53, "maj7"), (55, "sus2"), (60, "add9"), (52, "min7"), (53, "maj"), (55, "sus4")], 141),
                           "B": ([(53, "maj7"), (55, "maj"), (57, "min7"), (52, "min"), (53, "maj7"), (55, "maj"), (57, "min7"), (55, "sus2")], 142)},
                 rhythm=[[1.5, 0.5, 2], [1, 1, 1, 1], [2, 1, 1], [1, 0.5, 0.5, 2]]),
    # J4 공룡 알 축제: 손북이 들어간 밝은 4박 춤곡(새로 지은 곡). 축제가 열린 쥐라기 마을에서만 들린다.
    "dino_festival": dict(mood="B", key=62, bpm=120, beats=4, form="AABAB", rms=-20, comp_step=0.5, drum=True,
                          sections={"A": ([(62, "add9"), (59, "min7"), (55, "maj7"), (57, "maj"), (62, "add9"), (54, "min7"), (55, "maj"), (57, "sus4")], 151),
                                    "B": ([(55, "maj7"), (57, "maj"), (59, "min7"), (54, "min"), (55, "maj7"), (57, "maj"), (62, "maj"), (57, "sus2")], 152)},
                          rhythm=[[0.5, 0.5, 1, 1, 1], [1, 1, 0.5, 0.5, 1], [0.5, 0.5, 0.5, 0.5, 2], [1, 1, 2]]),
    # U2 땅속 마을: 물방울이 톡톡 떨어지는 듯한 느긋한 3박, 칼림바(새로 지은 곡)
    "cave": dict(mood="C", key=66, bpm=80, beats=3, form="AABA", rms=-21, comp_step=1.0,
                 sections={"A": ([(66, "add9"), (63, "min7"), (59, "maj7"), (61, "sus4"), (66, "maj7"), (58, "min7"), (59, "add9"), (61, "maj")], 161),
                           "B": ([(59, "maj7"), (61, "maj"), (63, "min7"), (58, "min7"), (59, "add9"), (61, "sus4"), (63, "min"), (61, "sus2")], 162)},
                 rhythm=[[0.5, 0.5, 2], [1, 0.5, 0.5, 1], [2, 0.5, 0.5], [1.5, 1.5]]),
    # U4 수정 빛 축제: 반짝반짝 뛰노는 4박 춤곡(새로 지은 곡). 축제가 열린 땅속 마을에서만 들린다.
    "cave_festival": dict(mood="B", key=69, bpm=116, beats=4, form="AABAB", rms=-20, comp_step=0.5, drum=True,
                          sections={"A": ([(69, "add9"), (66, "min7"), (62, "maj7"), (64, "maj"), (69, "maj"), (61, "min7"), (62, "add9"), (64, "sus4")], 171),
                                    "B": ([(62, "maj7"), (64, "maj"), (61, "min7"), (66, "min"), (62, "maj"), (64, "sus4"), (69, "add9"), (64, "sus2")], 172)},
                          rhythm=[[0.5, 0.5, 0.5, 0.5, 1, 1], [1, 0.5, 0.5, 1, 1], [1.5, 0.5, 0.5, 0.5, 1], [1, 1, 2]]),
    "build": dict(mood="C", key=70, bpm=96, beats=3, form="AABAAB", rms=-21, comp_step=1.0,
                  sections={"A": ([(70, "maj"), (67, "min"), (63, "maj"), (65, "maj"), (70, "maj"), (62, "min"), (63, "maj7"), (65, "sus2")], 41),
                            "B": ([(63, "maj7"), (65, "maj"), (62, "min7"), (67, "min"), (63, "maj7"), (65, "maj"), (60, "min7"), (65, "sus4")], 42)},
                  rhythm=[[1, 1, 1], [2, 1], [1.5, 0.5, 1], [1, 2]]),
}


def place(buf, t0, y, total):
    """곡 길이를 넘친 꼬리는 앞으로 접어 끊김 없는 되풀이를 만든다."""
    i = int(round(t0 * SR)) % total
    n = len(y)
    first = min(n, total - i)
    buf[i:i + first] += y[:first]
    rest = y[first:]
    while len(rest):
        k = min(len(rest), total)
        buf[:k] += rest[:k]
        rest = rest[k:]


def circular_reverb(x, rng, secs=1.8, wet=0.28):
    n = len(x)
    m = int(secs * SR)
    t = np.arange(m) / SR
    out = []
    for _ in range(2):
        ir = rng.normal(0, 1, m) * np.exp(-t * 6.9 / secs)
        ir = np.convolve(ir, np.ones(8) / 8, mode="same")
        ir[: int(0.012 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        irn = np.zeros(n)
        irn[:m] = ir[:n] if m > n else ir
        y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(irn), n)
        out.append(x * (1 - wet) + y * wet)
    return np.stack(out, axis=1)


def compose(name):
    s = SONGS[name]
    inst = Inst(sum(map(ord, name)))
    mood = s["mood"]
    beat = 60.0 / s["bpm"]
    bars_total = 8 * len(s["form"])
    total = int(round(bars_total * s["beats"] * beat * SR))
    buf = np.zeros(total)
    scale = s.get("scale", PENTA)
    key = s["key"]
    lo, hi = key - 1, key + 16
    melodies = {k: phrase(key, ch, s["beats"], s["rhythm"], seed, lo, hi, scale) for k, (ch, seed) in s["sections"].items()}
    sparse = s.get("sparse", False)
    for si, sec in enumerate(s["form"]):
        chords = s["sections"][sec][0]
        mel = melodies[sec]
        last_section = si == len(s["form"]) - 1
        for b in range(8):
            bar_i = si * 8 + b
            t0 = bar_i * s["beats"] * beat
            root, kind = chords[b]
            notes = chord_notes(root, kind)
            bn = root - 24 if root - 24 >= 36 else root - 12
            place(buf, t0, inst.bass(hz(bn), s["beats"] * beat * 0.9, 0.42 if not sparse else 0.26), total)
            if mood == "C":
                place(buf, t0, inst.pad([hz(n - 12) for n in notes[:3]], s["beats"] * beat, 0.2), total)
            step = s["comp_step"]
            pat = [0, 1, 2, 1, 0, 2, 1, 2]
            for i in range(int(s["beats"] / step)):
                m = notes[pat[i % len(pat)] % len(notes)]
                v = 0.2 if not sparse else 0.14
                if mood == "B":
                    y = inst.pluck(hz(m), step * beat, v + 0.08)
                else:
                    y = inst.kalimba(hz(m + 12 if not sparse else m), step * beat, v)
                place(buf, t0 + i * step * beat, y, total)
            if mood == "B":
                for i in range(int(s["beats"] * 2)):
                    place(buf, t0 + i * beat / 2, inst.shaker(0.12, 0.018 if i % 2 else 0.011), total)
            if s.get("drum"):
                for i in range(s["beats"]):
                    if i % 2 == 0:
                        place(buf, t0 + i * beat, inst.soft_drum(0.4, 0.28 if i == 0 else 0.18), total)
            # 선율: 마지막 구역 끝 마디는 끝맺지 않고 처음으로 이어지게 비운다
            if sparse and b % 2 == 1:
                continue
            for pos, d, m in mel[b]:
                if last_section and b == 7:
                    continue
                lead_v = 0.42 if not sparse else 0.28
                if mood == "B":
                    y = inst.marimba(hz(m), d * beat, lead_v)
                else:
                    y = inst.flute(hz(m), d * beat * 0.95, lead_v)
                place(buf, t0 + pos * beat, y, total)
            # 되풀이되는 구역의 두 번째부터는 위에서 칼림바·마림바가 가볍게 따라 친다
            if s["form"][:si].count(sec) >= 1 and not sparse:
                for pos, d, m in mel[b]:
                    if d >= 1 and pos % 2 == 0:
                        y = inst.kalimba(hz(m + 12), beat, 0.13) if mood == "C" else inst.marimba(hz(m + 12), beat, 0.12)
                        place(buf, t0 + pos * beat + beat * 0.5, y, total)
    if mood == "C" and name in ("title", "town", "build"):
        w = inst.wind(total / SR, 0.035)
        buf[: len(w)] += w[: total]
        r2 = rng_for(5)
        t = 3.0
        while t < total / SR - 1:
            y = np.concatenate([inst.bird(0.016), np.zeros(int(0.07 * SR)), inst.bird(0.012)])
            place(buf, t, y, total)
            t += r2.uniform(7, 13)
    st = circular_reverb(buf, rng_for(77), 2.2 if name == "quiz" else 1.8, 0.32 if mood == "C" else 0.22)
    rms = np.sqrt(np.mean(st ** 2)) + 1e-9
    st = st * (10 ** (s["rms"] / 20) / rms)
    lim = 10 ** (-1.0 / 20)
    if np.max(np.abs(st)) > lim:
        st = np.tanh(st / lim) * lim
    return st


def write_wav(path, data, sr=SR, channels=2):
    d = (np.clip(data, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(d.tobytes())


# ---------------- 효과음 (W1, OD-W12: 네모파 없이 부드럽게) ----------------
SR_SFX = 22050


def sfx():
    inst = Inst(9)

    def k(m, v=0.5):
        return inst.kalimba(hz(m), 0.3, v, SR_SFX)

    def mar(m, v=0.5):
        return inst.marimba(hz(m), 0.3, v, SR_SFX)

    def seq(parts, gap):
        n = int((gap * (len(parts) - 1)) * SR_SFX) + max(len(p) for p in parts)
        buf = np.zeros(n)
        for i, p in enumerate(parts):
            j = int(i * gap * SR_SFX)
            buf[j:j + len(p)] += p
        return buf

    def cut(y, secs):
        y = y[: int(secs * SR_SFX)].copy()
        f = min(len(y), int(0.04 * SR_SFX))
        y[-f:] *= np.linspace(1, 0, f)
        return y

    def glide(f0, f1, dur, v=0.4):
        t = t_axis(dur, SR_SFX)
        f = f0 + (f1 - f0) * (t / dur)
        ph = 2 * np.pi * np.cumsum(f) / SR_SFX
        y = np.sin(ph) + 0.15 * np.sin(2 * ph)
        return y * np.sin(np.pi * t / dur) ** 1.5 * v

    def soft_tap(dur=0.07, v=0.4, f=180):
        t = t_axis(dur, SR_SFX)
        return np.sin(2 * np.pi * f * t) * np.exp(-t * 60) * v

    out = {
        "click": cut(mar(84, 0.45), 0.09),
        "pop": cut(seq([k(79, 0.4), k(84, 0.35)], 0.05), 0.35),
        "correct": cut(seq([k(72), k(76), k(79), k(84, 0.55)], 0.09), 0.9),
        "wrong": cut(seq([mar(67, 0.4), mar(64, 0.35)], 0.16), 0.6),   # 부드럽게 내려가는 두 음(벌주는 느낌 없게)
        "coin": cut(seq([k(84, 0.45), k(88, 0.45)], 0.07), 0.6),
        "levelup": cut(seq([mar(67), mar(72), mar(76), mar(79), k(84), k(88, 0.55)], 0.09), 1.3),
        "achievement": cut(seq([k(76), k(79), k(84), k(88, 0.6)], 0.12), 1.4),
        "restore": cut(seq([k(60), k(64), k(67), k(72), k(76), k(79, 0.55)], 0.12), 1.6),
        "open": cut(glide(330, 520, 0.18, 0.35), 0.18),
        "close": cut(glide(520, 330, 0.16, 0.3), 0.16),
        "step": soft_tap(0.07, 0.35, 160),
    }
    for name, y in out.items():
        m = max(1e-6, np.max(np.abs(y)))
        y = y * min(1.0, 0.8 / m)
        write_wav(os.path.join(OUT_SFX, name + ".wav"), y, SR_SFX, 1)
        print("sfx", name, f"{len(y) / SR_SFX:.2f}s")


# 게임에 넣지 않는 곡(만드는 법은 남겨 둠, --all로 만들 수 있음)
UNUSED = {"quiz", "title", "town"}   # Joon 2026-12-19: 퀴즈 곡 없음, 처음·마을은 공개 곡(CC0)으로 바꿈


def main():
    if "--sfx-only" in sys.argv:
        sfx()
        return
    os.makedirs(OUT_MUSIC, exist_ok=True)
    have_ffmpeg = shutil.which("ffmpeg") is not None
    only = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--only=")]
    for name in SONGS:
        if only and name not in only:
            continue
        if name in UNUSED and "--all" not in sys.argv:
            continue
        st = compose(name)
        wav = os.path.join(OUT_MUSIC, name + ".wav")
        write_wav(wav, st)
        if have_ffmpeg:
            ogg = os.path.join(OUT_MUSIC, name + ".ogg")
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
            os.remove(wav)  # 게임에는 ogg만 넣는다
        print("music", name, f"{len(st) / SR:.1f}s")
    if "--no-sfx" not in sys.argv:
        sfx()


if __name__ == "__main__":
    main()
