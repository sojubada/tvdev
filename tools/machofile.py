"""Mach-O·IPA 정적 검사 (외부 의존 없음, 리눅스에서도 동작)."""
import plistlib, struct, zipfile

PLATFORMS = {1: "macOS", 2: "iOS", 3: "tvOS", 7: "iOS Simulator", 8: "tvOS Simulator", 6: "Catalyst"}
LOAD = {0xC: "strong", 0x80000018: "weak", 0x8000001F: "reexport", 0x20: "lazy"}


def ver(v):
    p = v & 0xFF
    return f"{v >> 16}.{(v >> 8) & 0xFF}" + (f".{p}" if p else "")


def slices(b):
    magic = struct.unpack_from(">I", b)[0]
    if magic == 0xCAFEBABE:
        n = struct.unpack_from(">I", b, 4)[0]
        for i in range(n):
            _, _, off, size, _ = struct.unpack_from(">5I", b, 8 + 20 * i)
            yield b[off:off + size]
    elif struct.unpack_from("<I", b)[0] == 0xFEEDFACF:
        yield b


def parse(b):
    out = []
    for s in slices(b):
        _, cpu, sub, ftype, ncmds, *_ = struct.unpack_from("<8I", s)
        info = dict(arch={0x0100000C: "arm64", 0x01000007: "x86_64"}.get(cpu, hex(cpu)), platform=None,
                    minos=None, sdk=None, dylibs=[], entitlements=None, signed=False, filetype=ftype, encrypted=False)
        off = 32
        for _ in range(ncmds):
            cmd, size = struct.unpack_from("<2I", s, off)
            if cmd == 0x32:
                p, mn, sdk = struct.unpack_from("<3I", s, off + 8)
                info.update(platform=PLATFORMS.get(p, str(p)), minos=ver(mn), sdk=ver(sdk))
            elif cmd in (0x25, 0x2F):  # 옛 형식 LC_VERSION_MIN_*
                mn, sdk = struct.unpack_from("<2I", s, off + 8)
                info.update(platform="iOS" if cmd == 0x25 else "tvOS", minos=ver(mn), sdk=ver(sdk))
            elif cmd in LOAD:
                no = struct.unpack_from("<I", s, off + 8)[0]
                info["dylibs"].append((s[off + no:off + size].split(b"\0")[0].decode(), LOAD[cmd]))
            elif cmd == 0x2C:
                info["encrypted"] = struct.unpack_from("<I", s, off + 16)[0] != 0
            elif cmd == 0x1D:
                info["signed"] = True
                so = struct.unpack_from("<I", s, off + 8)[0]
                if struct.unpack_from(">I", s, so)[0] == 0xFADE0CC0:
                    for i in range(struct.unpack_from(">I", s, so + 8)[0]):
                        _, bo = struct.unpack_from(">2I", s, so + 12 + 8 * i)
                        m, ln = struct.unpack_from(">2I", s, so + bo)
                        if m == 0xFADE7171:
                            info["entitlements"] = plistlib.loads(s[so + bo + 8:so + bo + ln])
            off += size
        out.append(info)
    return out


def is_macho(b):
    return len(b) > 32 and (b[:4] == b"\xcf\xfa\xed\xfe" or (b[:4] == b"\xca\xfe\xba\xbe" and b[4:8] < b"\0\0\0\x14"))


def vt(s):
    return tuple(int(x) for x in str(s).split("."))


def inspect_ipa(path, target="16.6"):
    """[(판정, 항목, 내용)] — 판정은 PASS/WARN/FAIL."""
    r = []
    add = lambda ok, name, d, bad="FAIL": r.append(("PASS" if ok else bad, name, str(d)))
    z = zipfile.ZipFile(path)
    names = z.namelist()
    apps = sorted({n.split("/")[1] for n in names if n.startswith("Payload/") and n.split("/")[1].endswith(".app")})
    add(len(apps) == 1, "Payload 구조", apps or "앱 없음")
    if len(apps) != 1:
        return r
    root = f"Payload/{apps[0]}/"
    pl = plistlib.loads(z.read(root + "Info.plist"))
    add(bool(pl.get("CFBundleIdentifier")), "번들 ID", pl.get("CFBundleIdentifier"))
    add(True, "버전", f"{pl.get('CFBundleShortVersionString')} ({pl.get('CFBundleVersion')})")
    add(3 in pl.get("UIDeviceFamily", []), "UIDeviceFamily=3(TV)", pl.get("UIDeviceFamily"))
    mo = pl.get("MinimumOSVersion", "0")
    add(vt(mo) <= vt(target), f"최소 OS ≤ {target}", mo)
    add(bool(pl.get("CFBundleIcons") or pl.get("TVTopShelfImage")), "앱 아이콘", "있음" if pl.get("CFBundleIcons") else "없음", "WARN")
    exe = root + pl["CFBundleExecutable"]
    add(exe in names, "실행 파일", pl["CFBundleExecutable"])
    if exe not in names:
        return r
    embedded = {n.split("/Frameworks/")[1].split("/")[0] for n in names if "/Frameworks/" in n}
    for n in names:
        if n.endswith("/"):
            continue
        with z.open(n) as f:
            head = f.read(64)
        if not is_macho(head):
            continue
        for m in parse(z.read(n)):
            tag = n[len(root):]
            add(m["platform"] == "tvOS", f"{tag} 플랫폼", f"{m['platform']} / {m['arch']} / sdk {m['sdk']}")
            add(m["arch"] == "arm64", f"{tag} 아키텍처", m["arch"])
            add(m["minos"] and vt(m["minos"]) <= vt(target), f"{tag} minos ≤ {target}", m["minos"])
            if m["encrypted"]:
                add(False, f"{tag} 암호화", "FairPlay 암호화됨 — 설치해도 실행 불가")
            miss = [d for d, k in m["dylibs"] if d.startswith("@rpath/") and k != "weak"
                    and d.split("/")[1] not in embedded and not d.startswith("@rpath/libswift")]
            add(not miss, f"{tag} 동봉 라이브러리", miss or "누락 없음")
            if n == exe:
                add(m["entitlements"] is not None, "권한(entitlements)",
                    sorted(m["entitlements"]) if m["entitlements"] else "서명에 없음 — 기본 권한으로만 동작", "WARN")
    return r


if __name__ == "__main__":
    import sys
    rows = inspect_ipa(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "16.6")
    for v, n, d in rows:
        print(f"{v}  {n}: {d}")
    sys.exit(any(v == "FAIL" for v, *_ in rows))
