#!/usr/bin/env python3
"""W4 이름 그대로 남긴 입구. W5부터 섬 세 개를 한 번에 쓰는 gen_islands.py를 부른다(섬 1 지도 상자 목록은 W4 그대로)."""
import os, runpy, sys

runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen_islands.py"), run_name="__main__")
