#!/usr/bin/env python3
"""W0 시안: 활동별 배경음악 미리 듣기 3가지 분위기 × 4장면(마을·탐험·퀴즈·내 집 짓기).

외부 음원·샘플을 쓰지 않고 수학으로만 소리를 만든다(저작권 걱정 없음, 인터넷 불필요).
레트로(네모파·8비트) 소리는 쓰지 않는다: 부드러운 배음 합성 + 잔향.

python3 gen_music_samples.py <출력폴더>
결과: <출력폴더>/<분위기>_<장면>.wav, 분위기별 미리 듣기 <분위기>_preview.wav (ffmpeg로 ogg 변환은 따로)
"""
import sys
import wave
import numpy as np

SR = 44100
RNG = np.random.default_rng(7)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


# ---------------- 악기 ----------------
def adsr(n, a, r, sustain_level=1.0, total=None):
    e = np.ones(n) * sustain_level
    na = max(1, int(a * SR))
    nr = max(1, int(r * SR))
    e[:na] = np.linspace(0, sustain_level, na) if na < n else np.linspace(0, sustain_level, n)[:na]
    if nr < n:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


def piano(f, dur, vel=0.6):
    t = t_axis(dur + 1.2)
    y = np.zeros_like(t)
    for k in range(1, 9):
        fk = f * k * (1 + 0.0004 * k * k)  # 조금 늘어난 배음
        if fk > 9000:
            break
        amp = (1.0 / k ** 1.7) * (0.6 + 0.4 * vel) ** (k - 1)
        y += amp * np.sin(2 * np.pi * fk * t) * np.exp(-t * (0.9 + 0.55 * k) * (1 + f / 900))
    y *= adsr(len(t), 0.006, 0.25)
    # 건반을 놓으면 빨리 줄어든다
    off = int(dur * SR)
    y[off:] *= np.exp(-np.arange(len(y) - off) / SR * 7)
    return y * vel


def music_box(f, dur, vel=0.5):
    t = t_axis(1.6)
    y = (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 6)
         + 0.08 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 12))
    return y * np.exp(-t * 2.6) * adsr(len(t), 0.002, 0.1) * vel


def marimba(f, dur, vel=0.6):
    t = t_axis(1.2)
    d = 3.0 + f / 260
    y = (np.sin(2 * np.pi * f * t) * np.exp(-t * d)
         + 0.18 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t * d * 3)
         + 0.04 * np.sin(2 * np.pi * f * 9.9 * t) * np.exp(-t * d * 6))
    click = RNG.normal(0, 1, len(t)) * np.exp(-t * 300) * 0.02
    return (y + click) * adsr(len(t), 0.003, 0.05) * vel


def kalimba(f, dur, vel=0.55):
    t = t_axis(1.8)
    y = (np.sin(2 * np.pi * f * t) * np.exp(-t * 2.2)
         + 0.22 * np.sin(2 * np.pi * f * 5.95 * t) * np.exp(-t * 9)
         + 0.06 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t * 4))
    return y * adsr(len(t), 0.003, 0.08) * vel


def pluck(f, dur, vel=0.4):
    t = t_axis(1.4)
    y = np.zeros_like(t)
    for k in range(1, 10):
        if f * k > 8000:
            break
        y += (1.0 / k ** 1.3) * np.sin(2 * np.pi * f * k * t + k) * np.exp(-t * (2.2 + 1.3 * k))
    return y * adsr(len(t), 0.004, 0.1) * vel


def flute(f, dur, vel=0.4):
    t = t_axis(dur + 0.3)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.0 * t) * np.clip(t / 0.5, 0, 1)
    ph = 2 * np.pi * f * np.cumsum(vib) / SR
    y = np.sin(ph) + 0.12 * np.sin(2 * ph) + 0.04 * np.sin(3 * ph)
    breath = np.convolve(RNG.normal(0, 1, len(t)), np.ones(40) / 40, mode="same") * 0.03
    return (y + breath) * adsr(len(t), 0.08, 0.25) * vel


def pad(freqs, dur, vel=0.18):
    t = t_axis(dur + 1.5)
    y = np.zeros_like(t)
    for f in freqs:
        for det in (-0.004, 0.0, 0.004):
            for k in range(1, 6):
                y += (1.0 / k ** 2.2) * np.sin(2 * np.pi * f * (1 + det) * k * t + RNG.uniform(0, 6))
    y /= max(1, len(freqs)) * 3
    return y * adsr(len(t), 1.2, 1.5) * vel


def bass(f, dur, vel=0.5):
    t = t_axis(dur + 0.4)
    y = np.sin(2 * np.pi * f * t) + 0.15 * np.sin(4 * np.pi * f * t)
    return y * adsr(len(t), 0.02, 0.3) * np.exp(-t * 0.8) * vel


def shaker(dur, vel=0.05):
    t = t_axis(dur)
    n = RNG.normal(0, 1, len(t))
    n = n - np.convolve(n, np.ones(6) / 6, mode="same")  # 낮은 소리 빼기
    n = np.convolve(n, np.ones(3) / 3, mode="same")  # 너무 높은 쉿 소리 줄이기
    return n * np.exp(-t * 40) * vel


def wind(dur, vel=0.03):
    n = RNG.normal(0, 1, int(dur * SR))
    k = 400
    n = np.convolve(n, np.ones(k) / k, mode="same") * 12
    t = t_axis(dur)
    return n * (0.6 + 0.4 * np.sin(2 * np.pi * 0.07 * t)) * vel


def bird(vel=0.03):
    t = t_axis(0.18)
    f = 2600 + 900 * np.sin(np.pi * t / 0.18)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.sin(np.pi * t / 0.18) ** 2 * vel


# ---------------- 곡 짓기 ----------------
MAJOR = [0, 2, 4, 5, 7, 9, 11]
PENTA = [0, 2, 4, 7, 9]


def chord_notes(root, kind):
    iv = {"maj": [0, 4, 7], "min": [0, 3, 7], "maj7": [0, 4, 7, 11], "min7": [0, 3, 7, 10],
          "sus2": [0, 2, 7], "add9": [0, 4, 7, 14], "dom7": [0, 4, 7, 10]}[kind]
    return [root + i for i in iv]


def scale_pitches(key, lo, hi, scale):
    out = []
    for m in range(lo, hi + 1):
        if (m - key) % 12 in scale:
            out.append(m)
    return out


def melody(key, chords, bars, beats, rhythm_bank, seed, lo, hi, scale=PENTA, end_long=True):
    """동기(2마디)를 만들고 되풀이해 8마디 악절(A A' B 끝맺음)을 만든 뒤, 두 번째 악절은
    같은 A A'에 B만 조금 바꾼다. 아이 음악은 되풀이가 많을수록 기억에 남고 편하다."""
    rng = np.random.default_rng(seed)
    pitches = scale_pitches(key, lo, hi, scale)

    def nearest(m):
        return min(pitches, key=lambda p: abs(p - m))

    def chord_pc(chord):
        return [x % 12 for x in chord_notes(*chord)]

    def make_bar(chord, start, rhythm):
        notes = []
        pos = 0.0
        cur = start
        pcs = chord_pc(chord)
        for d in rhythm:
            if d < 0:
                pos += -d
                continue
            if pos == 0 or abs(pos - beats / 2) < 1e-6:
                cand = [p for p in pitches if p % 12 in pcs] or pitches
                cur = min(cand, key=lambda p: abs(p - cur) + (4.5 if p == cur else 0.0) + (2.0 if abs(p - cur) > 7 else 0.0) + rng.uniform(0, 2.0))
            else:
                idx = pitches.index(nearest(cur))
                step = rng.choice([-1, 1, -2, 2, 0], p=[0.38, 0.38, 0.1, 0.1, 0.04])
                j = idx + step
                if j < 0 or j >= len(pitches):
                    j = idx - step  # 끝에 닿으면 반대로
                cur = pitches[int(np.clip(j, 0, len(pitches) - 1))]
            notes.append((pos, d, cur))
            pos += d
        return notes, cur

    def shift_to_chord(notes, chord):
        # 같은 모양(음 사이 간격)을 다음 화음에 맞게 옮긴다
        if not notes:
            return notes
        pcs = chord_pc(chord)
        first = notes[0][2]
        cand = [p for p in pitches if p % 12 in pcs] or pitches
        target = min(cand, key=lambda p: abs(p - first))
        delta = target - first
        return [(pos, d, nearest(m + delta)) for pos, d, m in notes]

    r_a = [rhythm_bank[rng.integers(len(rhythm_bank))] for _ in range(2)]
    r_b = [rhythm_bank[rng.integers(len(rhythm_bank))] for _ in range(2)]
    start = nearest(key + 7)
    a0, cur = make_bar(chords[0], start, r_a[0])
    a1, cur = make_bar(chords[1], cur, r_a[1])
    a2 = shift_to_chord(a0, chords[2 % len(chords)])
    a3 = shift_to_chord(a1, chords[3 % len(chords)])
    cur = a3[-1][2] if a3 else cur

    def b_part(c):
        b4, c = make_bar(chords[4 % len(chords)], c, r_b[0])
        b5, c = make_bar(chords[5 % len(chords)], c, r_b[1])
        b6, c = make_bar(chords[6 % len(chords)], c, r_a[0])
        b7 = [(0.0, beats * 0.75, nearest(key + 12) if key + 12 <= hi else nearest(key))] if end_long else make_bar(chords[7 % len(chords)], c, r_a[1])[0]
        return [b4, b5, b6, b7]

    phrase1 = [a0, a1, a2, a3] + b_part(cur)
    phrase2 = [a0, a1, a2, a3] + b_part(cur)
    all_bars = (phrase1 + phrase2) * (bars // 16 + 1)
    out = []
    for b in range(bars):
        for pos, d, m in all_bars[b]:
            out.append((b * beats + pos, d, m))
    return out


def render(events, total_dur):
    buf = np.zeros(int((total_dur + 4) * SR))
    for t0, y in events:
        i = int(t0 * SR)
        j = min(len(buf), i + len(y))
        buf[i:j] += y[: j - i]
    return buf


def reverb(x, secs=1.8, wet=0.28):
    n = int(secs * SR)
    t = np.arange(n) / SR
    out = []
    for ch in range(2):
        ir = RNG.normal(0, 1, n) * np.exp(-t * 6.9 / secs)
        ir = np.convolve(ir, np.ones(8) / 8, mode="same")  # 부드럽게
        ir[: int(0.012 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        size = 1 << int(np.ceil(np.log2(len(x) + n)))
        y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x)]
        out.append(x * (1 - wet) + y * wet)
    return np.stack(out, axis=1)


def master(st, rms_db=-20.0):
    rms = np.sqrt(np.mean(st ** 2)) + 1e-9
    st = st * (10 ** (rms_db / 20) / rms)
    peak = np.max(np.abs(st))
    lim = 10 ** (-1.0 / 20)
    if peak > lim:  # 부드러운 제한
        st = np.tanh(st / lim) * lim
    fade = int(1.5 * SR)
    st[:int(0.05 * SR)] *= np.linspace(0, 1, int(0.05 * SR))[:, None]
    st[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return st


def write_wav(path, st):
    data = (np.clip(st, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ---------------- 장면 ----------------
# chords: (뿌리음, 종류). 음 번호는 MIDI(60 = 가운데 도).
SCENES = {
    "town": dict(name="마을", key=65, bpm=92, beats=4, bars=16,
                 chords=[(65, "maj"), (60, "maj"), (62, "min"), (58, "maj"), (65, "maj"), (57, "min"), (58, "maj"), (60, "sus2")],
                 rhythm=[[1, 0.5, 0.5, 1, 1], [0.5, 0.5, 1, 0.5, 0.5, 1], [1.5, 0.5, 1, 1], [1, 1, 2]], seed=11, rms=-20),
    "explore": dict(name="탐험", key=62, bpm=100, beats=4, bars=16,
                    chords=[(62, "add9"), (64, "maj"), (62, "add9"), (67, "maj7"), (59, "min7"), (64, "maj"), (67, "maj7"), (69, "sus2")],
                    rhythm=[[0.5, 0.5, 1, 1, 1], [1.5, 0.5, 0.5, 0.5, 1], [0.5, 1, 0.5, 2], [1, 0.5, 0.5, 2]], seed=23, rms=-20),
    "quiz": dict(name="퀴즈·공부", key=60, bpm=72, beats=4, bars=16,
                 chords=[(60, "maj7"), (65, "maj7"), (57, "min7"), (67, "sus2"), (60, "maj7"), (65, "maj7"), (62, "min7"), (67, "sus2")],
                 rhythm=[[2, -1, 1], [3, -1], [1, 1, -2], [2, 2]], seed=31, rms=-23),
    "build": dict(name="내 집 짓기", key=70, bpm=96, beats=3, bars=16,
                  chords=[(70, "maj"), (67, "min"), (63, "maj"), (65, "maj"), (70, "maj"), (62, "min"), (63, "maj7"), (65, "sus2")],
                  rhythm=[[1, 1, 1], [2, 1], [1.5, 0.5, 1], [1, 2]], seed=41, rms=-21),
}

SETS = {
    "A": dict(name="포근한 피아노·오르골", lead=piano, counter=music_box, comp="piano", pad=True, extra=None),
    "B": dict(name="통통 마림바·우쿨렐레", lead=marimba, counter=marimba, comp="pluck", pad=False, extra="shaker"),
    "C": dict(name="숲속 칼림바·플루트", lead=flute, counter=kalimba, comp="kalimba", pad=True, extra="nature"),
}


def compose(set_id, scene_id):
    s = SCENES[scene_id]
    st = SETS[set_id]
    beat = 60.0 / s["bpm"]
    bar = beat * s["beats"]
    total = bar * s["bars"]
    ev = []
    chords = s["chords"]
    # 반주: 화음 펼치기(아르페지오)
    for b in range(s["bars"]):
        root, kind = chords[b % len(chords)]
        notes = chord_notes(root, kind)
        t0 = b * bar
        bass_note = root - 24 if root - 24 >= 36 else root - 12
        ev.append((t0, bass(hz(bass_note), bar * 0.9, 0.45 if scene_id != "quiz" else 0.28)))
        if st["pad"]:
            ev.append((t0, pad([hz(n - 12) for n in notes[:3]], bar, 0.16 if set_id == "A" else 0.2)))
        step = 0.5 if scene_id in ("town", "explore") else 1.0
        if scene_id == "quiz":
            step = 1.0
        n_steps = int(s["beats"] / step)
        pattern = [0, 1, 2, 1, 0, 2, 1, 2]
        for i in range(n_steps):
            m = notes[pattern[i % len(pattern)] % len(notes)]
            v = 0.22 if scene_id != "quiz" else 0.16
            comp = st["comp"]
            if comp == "piano":
                y = piano(hz(m), step * beat * 1.6, v)
            elif comp == "pluck":
                y = pluck(hz(m), step * beat, v + 0.08)
            else:
                y = kalimba(hz(m + 12 if scene_id != "quiz" else m), step * beat, v)
            ev.append((t0 + i * step * beat, y))
        if st["extra"] == "shaker" and scene_id != "quiz":
            for i in range(s["beats"] * 2):
                ev.append((t0 + i * beat / 2, shaker(0.12, 0.018 if i % 2 else 0.011)))
    # 선율: 퀴즈는 아주 드물게(생각을 방해하지 않게)
    lo, hi = (s["key"] - 1, s["key"] + 16)
    mel = melody(s["key"], chords, s["bars"], s["beats"], s["rhythm"], s["seed"] + ord(set_id), lo, hi)
    lead_vel = 0.42 if scene_id != "quiz" else 0.28
    for pos, d, m in mel:
        if scene_id == "quiz" and int(pos / bar) % 2 == 1:
            continue
        ev.append((pos * beat, st["lead"](hz(m), d * beat * 0.95, lead_vel)))
    # 대선율: 두 번째 악절에서만 위에서 가볍게
    if scene_id in ("town", "explore", "build"):
        for pos, d, m in mel:
            b = int(pos / s["beats"])
            if b >= 8 and (pos % 2 == 0) and d >= 1:
                ev.append((pos * beat + beat * 0.5, st["counter"](hz(m + 12), beat, 0.14)))
    buf = render(ev, total)
    if st["extra"] == "nature":
        w = wind(len(buf) / SR, 0.05)
        buf[: len(w)] += w
        rng = np.random.default_rng(5)
        for t in np.arange(3.0, total, rng.uniform(6, 11)):
            y = np.concatenate([bird(0.02), np.zeros(int(0.07 * SR)), bird(0.016)])
            i = int(t * SR)
            buf[i:i + len(y)] += y
    st_audio = reverb(buf, 2.2 if scene_id == "quiz" else 1.8, 0.32 if set_id != "B" else 0.22)
    return master(st_audio[: int((total + 2.5) * SR)], s["rms"])


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/w0_music"
    import os
    os.makedirs(out, exist_ok=True)
    for set_id in SETS:
        parts = []
        for scene_id in SCENES:
            a = compose(set_id, scene_id)
            write_wav(f"{out}/{set_id}_{scene_id}.wav", a)
            parts.append(a)
            parts.append(np.zeros((int(1.2 * SR), 2)))
            print(set_id, scene_id, f"{len(a) / SR:.1f}s", f"peak {np.max(np.abs(a)):.2f}")
        write_wav(f"{out}/{set_id}_preview.wav", np.concatenate(parts))


if __name__ == "__main__":
    main()
