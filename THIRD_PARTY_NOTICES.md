# 제3자 라이선스 고지

## Godot Engine (MIT)

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Godot에 포함된 다른 구성 요소(FreeType, ICU 등)의 라이선스 목록은 Godot 저장소의 COPYRIGHT.txt를 따른다.

## 글꼴 (SIL Open Font License 1.1)

- 나눔스퀘어라운드 Bold/ExtraBold(글) — © 2017 NAVER Corporation, licenses/OFL-nanumsquareround.txt. 받은 파일을 고치지 않고 넣었다.
- 주아 Regular(제목·단추·숫자) — © 2018 The Jua Project Authors, licenses/OFL-jua.txt

`assets/fonts/MindQuestSymbols.ttf`(✓ ✗ − • ↺ ↻ ❄ 일곱 기호와 문항에 나오는 한자 五 明 暖 木 殘 氷 泥 溫 環 砂 等 열한 글자)는 `tools/gen_symbol_font.py`가 그린 우리 것이다.

## 배경음악 (CC0 1.0, 퍼블릭 도메인 헌정)

CC0 곡은 출처를 밝힐 의무가 없지만, 고마운 마음으로 적어 둔다. 2026-12-19에 아래 페이지에서 이용 조건(CC0)을 확인했다. 게임에 넣을 때 소리 크기를 맞추고, 앞뒤 무음을 다듬고, 끝과 처음을 아주 짧게(5~10ms) 겹쳐 이어지게 했다.

| 쓰는 곳 | 곡 | 만든 사람 | 페이지 | 게임 파일 |
|---|---|---|---|---|
| 처음 화면 | JRPG Piano | Joth | https://opengameart.org/content/jrpg-piano | assets/audio/music/title_jrpg_piano.ogg |
| 마을 | Wintery loop | Emma_MA | https://opengameart.org/content/wintery-loop | assets/audio/music/town_wintery_loop.ogg |

그 밖의 배경음악과 효과음은 tools/gen_music.py가 수학으로 만든 것이다(외부 음원 없음).
