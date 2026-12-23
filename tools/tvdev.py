#!/usr/bin/env python3
"""tvdev — 애플TV 앱 개발 도구. 명령: doctor | check | inspect | new | run"""
import argparse, base64, glob, io, json, os, re, shutil, subprocess, sys, time, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
SWIFTC = shutil.which("swiftc") or "/opt/tvdev/swift/usr/bin/swiftc"

# (정규식, 판정, 이유) — 기존 작업에서 확인된 막다른 길
RULES = [
    (r"^\s*#if\s+DEBUG\b", "FAIL", "#if DEBUG — 릴리즈 빌드에서 로그가 사라짐"),
    (r"^\s*import\s+(WebKit|PDFKit|SafariServices|MessageUI|CoreTelephony|QuickLook)\b", "FAIL", "tvOS SDK 에 없는 프레임워크"),
    (r"/var/mobile/Media/", "FAIL", "저장이 막힌 경로"),
    (r"\bUIPrintPageRenderer\b", "FAIL", "tvOS 에서 SIGSEGV"),
    (r"\b(UIPasteboard|UIDocumentPickerViewController|UISwitch|UISlider|UIStepper|UIDatePicker|WKWebView|UIImpactFeedbackGenerator)\b", "FAIL", "tvOS 에 없는 API"),
    (r"\.documentDirectory\b", "WARN", "tvOS 실기기에서 Documents 쓰기 거부"),
    (r"#available\(iOS [\d.]+,\s*\*\)", "WARN", "tvOS 에서는 항상 참이 됨 — tvOS 버전을 함께 적을 것"),
]

def cfg(name):
    return json.load(open(f"{ROOT}/apps/{name}.json"))

def strip_guards(lines):
    """#if os(iOS) 등 tvOS 에서 빠지는 구간은 검사하지 않는다."""
    stack = []
    for i, l in enumerate(lines, 1):
        s = l.strip()
        if s.startswith("#if"):
            c = s[3:].strip()
            off = bool(re.fullmatch(r"os\((iOS|macOS|watchOS|visionOS)\)|!\s*os\(tvOS\)|canImport\((WebKit|PDFKit|SafariServices|QuickLook)\)", c))
            on = bool(re.fullmatch(r"os\(tvOS\)|!\s*os\(iOS\)", c))
            stack.append([off, on]); yield i, l; continue
        if s.startswith("#else") and stack:
            stack[-1] = [stack[-1][1], stack[-1][0]]; continue
        if s.startswith("#endif") and stack:
            stack.pop(); continue
        if not any(o for o, _ in stack):
            yield i, l

def cmd_check(a):
    bad = 0
    files = [f for f in glob.glob(f"{a.dir}/**/*.swift", recursive=True)
             if not re.search(r"/(vendor|\.build|build|DerivedData|Pods)/", f)]
    for f in files:
        for i, l in strip_guards(open(f, encoding="utf-8", errors="replace").read().splitlines()):
            if l.strip().startswith("//"):
                continue
            for rx, v, why in RULES:
                if re.search(rx, l):
                    bad += v == "FAIL"; print(f"{v}  {os.path.relpath(f, a.dir)}:{i}  {why}")
    if files and os.path.exists(SWIFTC):
        p = subprocess.run([SWIFTC, "-frontend", "-parse", *files], capture_output=True, text=True)
        errs = [l for l in p.stderr.splitlines() if ": error:" in l]
        bad += len(errs); print("\n".join("FAIL  " + e.replace(a.dir + "/", "") for e in errs[:20]))
        print(f"{'FAIL' if errs else 'PASS'}  Swift 문법: 파일 {len(files)}개, 오류 {len(errs)}개")
    else:
        print("WARN  Swift 문법: 검사 못 함(swiftc 없음 또는 swift 파일 0개)")
    for w in glob.glob(f"{a.dir}/.github/workflows/*.y*ml"):
        if shutil.which("actionlint"):
            p = subprocess.run(["actionlint", "-shellcheck=", w], capture_output=True, text=True)
            bad += p.returncode != 0; print(f"{'FAIL' if p.returncode else 'PASS'}  워크플로 {os.path.basename(w)} {p.stdout[:600]}")
    return bad > 0

def cmd_inspect(a):
    from machofile import inspect_ipa
    rows = inspect_ipa(a.ipa, a.target)
    for r in rows: print("{}  {}: {}".format(*r))
    return any(r[0] == "FAIL" for r in rows)

def cmd_new(a):
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{1,30}", a.name): sys.exit("이름은 영문자로 시작하는 영문·숫자만 됩니다")
    dst = os.path.join(a.dest, a.name)
    if os.path.exists(dst): sys.exit(f"이미 있음: {dst}")
    shutil.copytree(f"{ROOT}/sample/TVLab", dst)
    for f in glob.glob(f"{dst}/**/*", recursive=True):
        if os.path.isfile(f):
            t = open(f).read().replace("TVLab", a.name).replace("tvlab", a.name.lower()); open(f, "w").write(t)
    os.rename(f"{dst}/Sources/TVLabApp.swift", f"{dst}/Sources/{a.name}App.swift")
    print(dst)

def gh(*args, raw=False):
    p = subprocess.run(["gh", "api", *args], capture_output=True)
    if p.returncode: sys.exit(f"GitHub 요청 실패: {p.stderr.decode()[:400]}")
    return p.stdout if raw else (json.loads(p.stdout) if p.stdout.strip() else None)

def cmd_run(a):
    cfg(a.app)
    base = f"repos/{a.repo}/actions"
    t0 = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() - 5))
    gh("-X", "POST", f"{base}/workflows/tvdev.yml/dispatches", "-f", f"ref={a.ref}", "-f", f"inputs[app]={a.app}",
       "-f", f"inputs[mode]={a.mode}", "-f", f"inputs[runtime]={a.runtime}", "-f", f"inputs[release]={'true' if a.release else 'false'}")
    run = None
    for _ in range(20):
        time.sleep(4)
        rs = [r for r in gh(f"{base}/workflows/tvdev.yml/runs?event=workflow_dispatch&per_page=5")["workflow_runs"] if r["created_at"] >= t0]
        if rs: run = rs[0]; break
    if not run: sys.exit("실행이 생기지 않음")
    print("실행:", run["html_url"], flush=True)
    end = time.time() + a.wait
    while run["status"] != "completed":
        if time.time() > end: print("아직 진행 중"); return 2
        time.sleep(20); run = gh(f"{base}/runs/{run['id']}")
    out = f"{ROOT}/results/{run['id']}"; os.makedirs(out, exist_ok=True)
    for art in gh(f"{base}/runs/{run['id']}/artifacts")["artifacts"]:
        zipfile.ZipFile(io.BytesIO(gh(f"{base}/artifacts/{art['id']}/zip", raw=True))).extractall(f"{out}/{art['name']}")
    print("결론:", run["conclusion"], "\n결과:", out)
    for f in glob.glob(f"{out}/*/report.md"): print(open(f).read())
    return run["conclusion"] != "success"

def cmd_doctor(a):
    bad = 0
    def row(ok, n, d, soft=False):
        nonlocal bad; bad += (not ok and not soft); print(f"{'PASS' if ok else 'WARN' if soft else 'FAIL'}  {n}: {d}")
    v = subprocess.run([SWIFTC, "--version"], capture_output=True, text=True).stdout.splitlines()[:1] if os.path.exists(SWIFTC) else []
    row(bool(v), "Swift 문법 검사기", v[0] if v else "없음")
    row(bool(shutil.which("actionlint")), "워크플로 검사기", shutil.which("actionlint") or "없음")
    row(bool(shutil.which("gh")), "gh", shutil.which("gh") or "없음")
    row(bool(shutil.which("xcodebuild")), "로컬 Xcode", "있음" if shutil.which("xcodebuild") else "없음 → GitHub macOS 러너 사용", soft=True)
    for f in sorted(glob.glob(f"{ROOT}/apps/*.json")):
        c = json.load(open(f)); ok = os.path.exists(f"{ROOT}/{c['scenario']}")
        json.load(open(f"{ROOT}/{c['scenario']}")); row(ok, f"앱 {os.path.basename(f)[:-5]}", c.get("repo") or c["path"])
    return bad > 0

p = argparse.ArgumentParser(); s = p.add_subparsers(dest="c", required=True)
s.add_parser("doctor")
q = s.add_parser("check"); q.add_argument("dir")
q = s.add_parser("inspect"); q.add_argument("ipa"); q.add_argument("--target", default="16.6")
q = s.add_parser("new"); q.add_argument("name"); q.add_argument("--dest", default=".")
q = s.add_parser("run"); q.add_argument("app"); q.add_argument("--repo", required=True); q.add_argument("--ref", default="main")
q.add_argument("--mode", default="both", choices=["sim", "device", "both"]); q.add_argument("--runtime", default="16.4")
q.add_argument("--release", action="store_true"); q.add_argument("--wait", type=int, default=540)
if __name__ == "__main__":
    a = p.parse_args(); sys.exit(globals()["cmd_" + a.c](a))
