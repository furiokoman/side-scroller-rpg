#!/usr/bin/env python3
"""Builds assets/fonts/chinese.ttf: Noto Sans SC cut down to the common
characters (GB 2312 level 1, 3755 of them), Chinese punctuation and whatever
else locale/zh_CN.po uses. The full font has 10 MB, this one about 1 MB.

Needs `pip install fonttools` and NotoSansSC_600SemiBold.ttf, for example from
the npm package @expo-google-fonts/noto-sans-sc.

  tools/fonts/make_chinese_font.py NotoSansSC_600SemiBold.ttf
"""
import os
import subprocess
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

chars = set(open("locale/zh_CN.po", encoding="utf-8").read())
for row in range(0xB0, 0xD8):        # GB 2312 level 1
    for cell in range(0xA1, 0xFF):
        chars.add(bytes([row, cell]).decode("gb2312", errors="ignore"))
for code in [*range(0x3000, 0x3020), *range(0xFF00, 0xFF61)]:   # 、。《》 ，！？（）
    chars.add(chr(code))
# Everything else comes from the game's normal font.
text = "".join(sorted(c for c in chars if c and ord(c) >= 0x2E80))

subprocess.run([
    sys.executable, "-m", "fontTools.subset", sys.argv[1], "--text=" + text,
    "--output-file=assets/fonts/chinese.ttf", "--no-hinting", "--desubroutinize",
    "--layout-features=", "--name-IDs=0,1,2,13,14",
], check=True)
print(len(text), "characters,", os.path.getsize("assets/fonts/chinese.ttf") // 1024, "KB")
