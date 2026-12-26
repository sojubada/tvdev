#!/usr/bin/env python3
"""표본 게임 파일(가짜)과 256px 아이콘을 만든다. 상용 게임의 이름·그림은 쓰지 않는다."""
import os, sys
from PIL import Image, ImageDraw
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
G = [  # 파일, 제목, id, 개발사, 버전, 종류, 번호, 색
 ("a-forest.nsp", "Animal Forest Days", "0100aaaa00010000", "Sample Studio", "1.0.0", "Application", 0, ("#8fd6a0", "#2f8f5b")),
 ("a-forest-upd1.nsp", "", "0100aaaa00010800", "", "2.0.5", "Patch", 65536, None),
 ("a-forest-upd [0100aaaa00010800][v1900544][아주 긴 파일 이름 업데이트 2.0.6 한국어 포함판].nsp", "", "0100aaaa00010800", "", "2.0.6", "Patch", 1900544, None),
 ("a-forest-dlc.nsp", "", "0100aaaa00011001", "", "1.0.0", "AddOnContent", 0, None),
 ("b-bright.nsp", "Bright White Kart 8 Deluxe", "0100aaaa00020000", "Sample Studio", "3.0.3", "Application", 0, ("#ffffff", "#ffe9a8")),
 ("c-noicon.nro", "Homebrew Launcher", "0100aaaa00030000", "", "", "Application", 0, None),
 ("d-long.xci", "The Very Long Adventure Title of the Kingdom: Director's Cut Complete Edition", "0100aaaa00040000", "Sample Entertainment Co., Ltd.", "1.2.1", "Application", 0, ("#3b5bdb", "#c2255c")),
 ("e-dark.nsp", "Metro Night", "0100aaaa00050000", "Dark Works", "1.0.2", "Application", 0, ("#181820", "#c92a2a")),
 ("f-hangul.nsp", "별의 모험 디스커버리", "0100aaaa00060000", "표본 게임즈", "1.0.0", "Application", 0, ("#ff9ecb", "#7ec8ff")),
]
for f, t, i, d, v, k, n, col in G:
    p = os.path.join(out, f)
    open(p, "w", encoding="utf-8").write("\n".join([t, i, d, v, k, str(n)]))
    if col:
        im = Image.new("RGB", (256, 256), col[0]); g = ImageDraw.Draw(im)
        g.ellipse((60, 60, 256, 256), fill=col[1]); g.rectangle((0, 0, 255, 255), outline=col[1], width=6)
        g.text((20, 20), t[:18].encode("ascii", "replace").decode(), fill=col[1])
        im.save(p + ".jpg", quality=90)
