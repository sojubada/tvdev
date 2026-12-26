#!/usr/bin/env python3
"""MeloNX tvOS 화면을 시뮬레이터에서 돌리기 위한 준비. target/ 사본만 고친다.

코어(NativeAOT)·SDL·MoltenVK 는 실기기용(appletvos)만 있으므로 링크에서 빼고,
같은 이름의 빈 함수(suites/melonx/stub.m + 자동 생성분)로 대신한다. 게임 실행은 되지 않는다."""
import re, sys
root, sdl = sys.argv[1], sys.argv[2]
spec = open(f"{root}/project-tvos.yml", encoding="utf-8").read()
spec = re.sub(r"(?m)^      - framework: .*\n(?:        \w+: .*\n)*", "", spec)
spec = spec.replace('          - "$(SRCROOT)/src/MeloNX/MeloNX/Core"\n',
                    f'          - "$(SRCROOT)/src/MeloNX/MeloNX/Core"\n          - "{sdl}"\n')
assert sdl in spec and "- framework:" not in spec
open(f"{root}/project.yml", "w", encoding="utf-8").write(spec)

hand = open("suites/melonx/stub.m", encoding="utf-8").read()
names = set(re.findall(r'@_silgen_name\("(\w+)"\)', open(f"{root}/src/MeloNX/MeloNX/Core/Ryujinx.swift", encoding="utf-8").read()))
have = set(re.findall(r"\b(\w+)\s*\([^;{]*\)\s*\{", hand))
auto = "".join(f"long {n}(void) {{ return 0; }}\n" for n in sorted(names - have))
open(f"{root}/tvos/App/TVStub.m", "w", encoding="utf-8").write(hand)
open(f"{root}/tvos/App/TVStubAuto.c", "w", encoding="utf-8").write("#pragma clang diagnostic ignored \"-Wbuiltin-requires-header\"\n" + auto)
print("자동 빈 함수:", ", ".join(sorted(names - have)))
