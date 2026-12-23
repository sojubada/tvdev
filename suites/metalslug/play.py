#!/usr/bin/env python3
"""macOS 전용: 게임을 띄워 조종기가 놀게 하고 화면·기록을 모은다. run.json 의 sessions 를 차례로 돈다."""
import argparse, glob, json, os, plistlib, shutil, subprocess, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../tools"))
from tvsim import footprint_mb, launchd_pid, pick_device, sh, simctl
ap = argparse.ArgumentParser(); ap.add_argument("--app"); ap.add_argument("--out"); ap.add_argument("--run")
a = ap.parse_args(); out = os.path.abspath(a.out); run = json.load(open(a.run)); t0 = time.time()
bid = plistlib.load(open(f"{a.app}/Info.plist", "rb"))["CFBundleIdentifier"]
udid, dev, rt = pick_device("16.4"); print(dev, rt)
simctl("bootstatus", udid, "-b", timeout=900); simctl("install", udid, a.app)
for s in run["sessions"]:
    d = f"{out}/{s['name']}"; os.makedirs(d, exist_ok=True)
    simctl("launch", udid, bid, *s["args"])
    t = time.time(); n = 0; mem = []
    while time.time() - t < s["seconds"]:
        simctl("io", udid, "screenshot", "--type=png", f"{d}/x.png", check=False)
        sh("sips", "-Z", "960", "-s", "format", "jpeg", f"{d}/x.png", "--out", f"{d}/{n:03d}-{time.time() - t:05.1f}s.jpg", check=False)
        n += 1
        if n % 10 == 1:
            p = launchd_pid(udid, bid); mem.append(footprint_mb(p)[0] if p else None)
        time.sleep(max(0, s.get("every", 2) - 1))
    if os.path.exists(f"{d}/x.png"): shutil.move(f"{d}/x.png", f"{d}/last.png")
    alive = launchd_pid(udid, bid)
    simctl("terminate", udid, bid, check=False)
    c = simctl("get_app_container", udid, bid, "data").stdout.strip()
    for f in glob.glob(f"{c}/Library/Caches/*.log") + glob.glob(f"{c}/Library/Caches/Diag/*.log", recursive=True): shutil.move(f, d)
    print(s["name"], "생존" if alive else "종료됨", "MB", mem, flush=True)
simctl("shutdown", udid, check=False)
for f in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/**/MetalSlug*.ips"), recursive=True): shutil.copy(f, out)
