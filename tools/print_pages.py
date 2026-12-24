#!/usr/bin/env python3
"""가상 프린터가 받은 URF·PWG 파일을 풀어 쪽마다 PNG 와 한 줄 설명을 남긴다. 앱 코드와 따로 짠 풀개라 서로 검산이 된다.

python3 tools/print_pages.py 받은폴더 나갈폴더
"""
import pathlib, struct, sys
from PIL import Image


def pages(b):
    if b[:8] == b"UNIRAST\0":
        i = 12
        while i < len(b):
            h = b[i:i + 32]; i += 32
            w, t, dpi = struct.unpack(">III", h[12:24])
            d, i = body(b, i, w, t, h[0] // 8)
            yield w, t, dpi, h[0] // 8, f"urf cs={h[1]} duplex={h[2]} q={h[3]}", d
    elif b[:4] == b"RaS2":
        i = 4
        while i < len(b):
            h = b[i:i + 1796]; i += 1796
            n = lambda at: struct.unpack(">i", h[at:at + 4])[0]
            d, i = body(b, i, n(372), n(376), n(388) // 8)
            yield n(372), n(376), n(276), n(388) // 8, f"pwg cs={n(400)} duplex={n(272)} tumble={n(368)} back={n(456)},{n(460)} media={h[1732:1796].rstrip(bytes(1)).decode()}", d


def body(b, i, w, t, bpp):
    out, line = [], w * bpp
    while len(out) < t:
        rep = b[i] + 1; i += 1
        row = bytearray()
        while len(row) < line:
            c = b[i]; i += 1
            if c < 128:
                row += b[i:i + bpp] * (c + 1); i += bpp
            elif c == 128:
                row += b"\xff" * (line - len(row))
            else:
                k = (257 - c) * bpp; row += b[i:i + k]; i += k
        assert len(row) == line, f"줄 길이 {len(row)} != {line}"
        out += [bytes(row)] * rep
    assert len(out) == t, f"줄 수 {len(out)} != {t}"
    return b"".join(out), i


def main(src, dst):
    for f in sorted(pathlib.Path(src).rglob("*")):
        if not f.is_file() or f.suffix in (".log", ".pdf", ".key", ".crt"):
            continue
        b = f.read_bytes()
        if b[:8] != b"UNIRAST\0" and b[:4] != b"RaS2":
            print("건너뜀", f, b[:8]); continue
        try:
            for k, (w, t, dpi, bpp, what, d) in enumerate(pages(b), 1):
                ink = 100 * (1 - sum(d[::997]) / 255 / max(1, len(d[::997])))
                print(f"{f.parent.name}/{f.name} 쪽{k} {w}x{t} {dpi}dpi {bpp * 8}bit {what} 잉크 {ink:.2f}%")
                if k <= 4:
                    im = Image.frombytes("RGB" if bpp == 3 else "L", (w, t), d)
                    im.resize((max(1, w * 100 // dpi), max(1, t * 100 // dpi)), Image.LANCZOS).save(f"{dst}/{f.parent.name}-{f.stem[:40]}-{k}.png")
        except Exception as e:
            print("풀지 못함", f, len(b), repr(e))


if __name__ == "__main__":
    main(*sys.argv[1:])
