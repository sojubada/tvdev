#!/usr/bin/env python3
"""macOS 전용: 시뮬레이터 부팅 → 설치 → 실행 → 리모컨 시나리오 → 점검표."""
import argparse, glob, json, os, plistlib, re, shutil, subprocess, sys, time

def sh(*a, check=True, timeout=600, env=None):
    p = subprocess.run(a, capture_output=True, text=True, timeout=timeout, env=env)
    if check and p.returncode:
        raise RuntimeError(f"{' '.join(a[:6])} → {p.returncode}\n{p.stdout[-1500:]}\n{p.stderr[-1500:]}")
    return p

simctl = lambda *a, **k: sh("xcrun", "simctl", *a, **k)

def pick_device(want):
    rts = [r for r in json.loads(simctl("list", "-j", "runtimes").stdout)["runtimes"]
           if r.get("isAvailable") and "tvOS" in r["name"]]
    if want:
        rts = [r for r in rts if r["version"].startswith(want)]
    if not rts:
        raise RuntimeError(f"사용 가능한 tvOS 런타임 없음 (요청: {want or '최신'})")
    rt = max(rts, key=lambda r: [int(x) for x in r["version"].split(".")])
    types = rt.get("supportedDeviceTypes") or json.loads(simctl("list", "-j", "devicetypes").stdout)["devicetypes"]
    tv = [t for t in types if "Apple-TV" in t["identifier"]]
    # 실기기와 같은 3세대 4K 를 우선. '(at 1080p)' 는 뺀다.
    tv.sort(key=lambda t: ("1080" in t["name"], "3rd" not in t["name"], "4K" not in t["name"]))
    udid = simctl("create", "tvdev", tv[0]["identifier"], rt["identifier"]).stdout.strip()
    return udid, tv[0]["name"], rt["version"]

def launchd_pid(udid, bid):
    out = simctl("spawn", udid, "launchctl", "list", check=False).stdout
    m = re.search(rf"^(\d+)\s+\S+\s+UIKitApplication:{re.escape(bid)}\b", out, re.M)
    return int(m[1]) if m else None

def footprint_mb(pid):
    p = sh("footprint", "-p", str(pid), check=False, timeout=60)
    m = re.search(r"phys_footprint:\s*([\d.]+)\s*(KB|MB|GB)", p.stdout) or re.search(r"Footprint:\s*([\d.]+)\s*(KB|MB|GB)", p.stdout)
    if m:
        return round(float(m[1]) * {"KB": 1 / 1024, "MB": 1, "GB": 1024}[m[2]], 1), "footprint"
    p = sh("ps", "-o", "rss=", "-p", str(pid), check=False)
    return (round(int(p.stdout) / 1024, 1), "rss") if p.stdout.strip() else (None, "측정 실패")

def shot_stats(path):
    from PIL import Image, ImageStat
    im = Image.open(path).convert("L")
    return im.size, round(ImageStat.Stat(im).stddev[0], 1)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app", required=True); ap.add_argument("--config", required=True, help="apps/*.json")
    ap.add_argument("--dir", default="", help="앱 소스 폴더(표본 문서 경로의 기준)")
    ap.add_argument("--probe", required=True, help="xcodegen 으로 만든 probe 프로젝트 경로")
    ap.add_argument("--out", default="out"); ap.add_argument("--runtime", default="")
    ap.add_argument("--mem-limit", type=float, default=2097)
    a = ap.parse_args()
    cfg = json.load(open(a.config))
    out = os.path.abspath(a.out); os.makedirs(out, exist_ok=True)
    rows = []
    def add(v, n, d=""):
        rows.append(dict(verdict=v, name=n, detail=str(d))); print(f"{v}  {n}: {d}", flush=True)
    info = plistlib.load(open(f"{a.app}/Info.plist", "rb"))
    bid, exe = info["CFBundleIdentifier"], info["CFBundleExecutable"]
    udid = data = None; meta = dict(bundle_id=bid, version=info.get("CFBundleShortVersionString"))
    t_start = time.time()
    try:
        udid, dev, rt = pick_device(a.runtime)
        meta.update(device=dev, tvos=rt)
        simctl("bootstatus", udid, "-b", timeout=900)
        add("PASS", "시뮬레이터 부팅", f"{dev}, tvOS {rt}, {time.time() - t_start:.0f}초")
        simctl("install", udid, a.app)
        data = simctl("get_app_container", udid, bid, "data").stdout.strip()
        add("PASS", "설치", bid)
        seeded = 0
        for pat, dst in cfg.get("seed", {}).items():
            os.makedirs(f"{data}/{dst}", exist_ok=True)
            for i, f in enumerate(sorted(glob.glob(os.path.join(a.dir, pat)))):
                q = shutil.copy(f, f"{data}/{dst}/"); m = time.time() - 60 * i
                os.utime(q, (m, m)); seeded += 1      # 이름 순서 = 최근 순서
        if cfg.get("seed"):
            add("PASS" if seeded else "FAIL", "표본 문서 넣기", f"{seeded}개")
        if cfg.get("readonly_documents"):     # 실기기처럼 Documents 쓰기를 막는다
            os.makedirs(f"{data}/Documents", exist_ok=True); os.chmod(f"{data}/Documents", 0o500)
        simctl("launch", udid, bid)
        time.sleep(8)
        pid = launchd_pid(udid, bid)
        add("PASS" if pid else "FAIL", "실행 8초 후 생존", f"pid {pid}" if pid else "프로세스 없음 — 시작 직후 종료")
        p = f"{out}/00-launch.png"
        simctl("io", udid, "screenshot", p)
        size, dev_ = shot_stats(p)
        add("PASS" if dev_ > 2 else "FAIL", "첫 화면이 비어 있지 않음", f"{size[0]}×{size[1]}, 밝기 편차 {dev_}")
        if pid:
            mb, how = footprint_mb(pid)
            add("WARN" if mb is None else "PASS" if mb < a.mem_limit * .8 else "WARN" if mb < a.mem_limit else "FAIL",
                "메모리(시작 직후)", f"{mb}MB / 기기 상한 {a.mem_limit:.0f}MB ({how})")
        simctl("terminate", udid, bid, check=False)

        env = dict(os.environ, TEST_RUNNER_TVDEV_BUNDLE_ID=bid, TEST_RUNNER_TVDEV_OUT=out,
                   TEST_RUNNER_TVDEV_SCENARIO=os.path.abspath(cfg["scenario"]),
                   TEST_RUNNER_TVDEV_ARGS="\n".join(cfg.get("launch_args", [])))
        t = sh("xcodebuild", "test", "-project", a.probe, "-scheme", "TVProbe", "-destination", f"id={udid}",
               "-derivedDataPath", "build-probe", "CODE_SIGNING_ALLOWED=NO", check=False, timeout=2400, env=env)
        open(f"{out}/xcodebuild-test.log", "w").write(t.stdout + t.stderr)
        rj = f"{out}/scenario.json"
        if os.path.exists(rj):
            steps = json.load(open(rj))
            for s in steps:
                add(s["verdict"], f"리모컨 {s['index']:02d} {s['name']}", s["detail"])
            if t.returncode and all(s["verdict"] == "PASS" for s in steps):
                add("FAIL", "시나리오 완주", "중간에 멈춤 — xcodebuild-test.log 확인")
        else:
            add("FAIL", "시나리오 실행", "결과 없음: " + " / ".join(re.findall(r"error: .*", t.stdout + t.stderr)[:3]))
        pid = launchd_pid(udid, bid)
        if pid:
            mb, how = footprint_mb(pid)
            add("WARN" if mb is None else "PASS" if mb < a.mem_limit * .8 else "WARN" if mb < a.mem_limit else "FAIL",
                "메모리(시나리오 후)", f"{mb}MB / 기기 상한 {a.mem_limit:.0f}MB ({how})")
    except Exception as e:
        add("FAIL", "환경", str(e).replace("\n", " ")[:900])
    finally:
        time.sleep(3)
        crash = []
        for f in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/**/*.ips"), recursive=True):
            if os.path.getmtime(f) >= t_start and os.path.basename(f).startswith(exe):
                crash.append(os.path.basename(f)); sh("cp", f, out, check=False)
        add("FAIL" if crash else "PASS", "크래시 리포트", ", ".join(crash) or "0건")
        if udid:
            pred = f'process == "{exe}" AND (subsystem == "{bid}" OR messageType >= 16)'
            lg = simctl("spawn", udid, "log", "show", "--style", "compact", "--info", "--debug", "--last",
                        f"{int((time.time() - t_start) / 60) + 1}m", "--predicate", pred, check=False, timeout=300).stdout
            open(f"{out}/app.log", "w").write(lg)
            own = [l for l in lg.splitlines() if f"[{bid}:" in l]
            # 시스템 로그는 양이 많으면 버려진다. 앱이 파일로 남긴 로그가 있으면 그것을 기준으로 삼는다.
            filed = []
            if cfg.get("collect") and data:
                for f in sorted(glob.glob(f"{data}/{cfg['collect']}", recursive=True)):
                    if os.path.isfile(f):
                        shutil.copy(f, f"{out}/file-{os.path.basename(f)}")
                        filed += open(f, encoding="utf-8", errors="replace").read().splitlines()
                add("PASS" if filed else "WARN", "앱 파일 로그", f"{len(filed)}줄")
            judged = filed or own
            errs = [l for l in own if re.search(r"\s[EF]\s", l[:60])]
            add("PASS" if own else "WARN", "앱 로그 수집", f"자체 로그 {len(own)}줄, 그중 오류 {len(errs)}줄")
            for name, rx, least in cfg.get("log_expect", []):
                hit = [l for l in judged if re.search(rx, l)]
                add("PASS" if len(hit) >= least else "FAIL", f"로그: {name}", f"{len(hit)}건(기대 {least}건 이상)" + (" — " + hit[-1].split("] ", 1)[-1][:220] if hit else ""))
            for name, rx in cfg.get("log_forbid", []):
                hit = [l for l in judged if re.search(rx, l)]
                add("FAIL" if hit else "PASS", f"로그: {name}", hit[0].split("] ", 1)[-1][:300] if hit else "0건")
            if errs:
                add("WARN", "앱 오류 로그", errs[0][-200:])
            simctl("shutdown", udid, check=False); simctl("delete", udid, check=False)
    n = {v: sum(r["verdict"] == v for r in rows) for v in ("PASS", "WARN", "FAIL")}
    json.dump(dict(meta=meta, summary=n, rows=rows), open(f"{out}/report.json", "w"), ensure_ascii=False, indent=1)
    icon = dict(PASS="✅", WARN="⚠️", FAIL="❌")
    md = [f"## tvdev 점검표 — {bid}", "", f"통과 {n['PASS']} · 주의 {n['WARN']} · 실패 {n['FAIL']}  ",
          f"{meta.get('device', '?')}, tvOS {meta.get('tvos', '?')} 시뮬레이터", "", "| | 항목 | 내용 |", "|---|---|---|"]
    md += [f"| {icon[r['verdict']]} | {r['name']} | {r['detail'].replace('|', '/')} |" for r in rows]
    open(f"{out}/report.md", "w").write("\n".join(md) + "\n")
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        open(os.environ["GITHUB_STEP_SUMMARY"], "a").write("\n".join(md) + "\n")
    return n["FAIL"] > 0

if __name__ == "__main__":
    sys.exit(main())
