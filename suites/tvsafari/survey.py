#!/usr/bin/env python3
"""macOS 전용: 시뮬레이터에서 앱 안의 SiteSurvey 를 돌리고, 화면·메모리·로그·크래시를 모은다."""
import argparse, glob, json, os, plistlib, re, shutil, signal, subprocess, sys, time
from PIL import Image, ImageStat
sys.path.insert(0, "tools")
from tvsim import sh, simctl, launchd_pid

ap = argparse.ArgumentParser()
ap.add_argument("--app", required=True); ap.add_argument("--out", default="out"); ap.add_argument("--runtime", default="16.4")
ap.add_argument("--ids", required=True); ap.add_argument("--shard", type=int, default=0); ap.add_argument("--shards", type=int, default=1)
ap.add_argument("--ab", action="store_true")
ap.add_argument("--prefs", default="")  # 조각마다 다른 설정으로 같은 사이트를 돈다: "A=NO,B=YES+C=NO" (빈 칸은 그대로)
a = ap.parse_args()
PREFS = a.prefs.split(",")[a.shard % len(a.prefs.split(","))]
SAME = a.ab or bool(a.prefs)
OUT = os.path.abspath(a.out); os.makedirs(f"{OUT}/shots", exist_ok=True)

def ids(spec):
    r = set()
    for p in spec.split(","):
        lo, _, hi = p.partition("-"); r |= set(range(int(lo), int(hi or lo) + 1))
    return r
sites = [s for s in json.load(open("suites/tvsafari/sites.json")) if s["id"] in ids(a.ids)][0 if SAME else a.shard::1 if SAME else a.shards]
info = plistlib.load(open(f"{a.app}/Info.plist", "rb")); bid, exe = info["CFBundleIdentifier"], info["CFBundleExecutable"]
START = time.time()
host = open(f"{OUT}/host.jsonl", "a")
def note(**k):
    k["at"] = round(time.time() - START, 1); host.write(json.dumps(k, ensure_ascii=False) + "\n"); host.flush(); print(k, flush=True)

rts = [r for r in json.loads(simctl("list", "-j", "runtimes").stdout)["runtimes"] if r.get("isAvailable") and "tvOS" in r["name"] and r["version"].startswith(a.runtime)]
rt = rts[-1]
types = [t for t in rt.get("supportedDeviceTypes", []) if "Apple-TV" in t["identifier"]]
types.sort(key=lambda t: ("1080" not in t["name"], "3rd" not in t["name"]))
udid = simctl("create", "tvsafari", types[0]["identifier"], rt["identifier"]).stdout.strip()
simctl("bootstatus", udid, "-b", timeout=1200)
for k in (("AppleLanguages", "-array", "ko-KR", "en-US"), ("AppleLocale", "-string", "ko_KR")):
    simctl("spawn", udid, "defaults", "write", "-g", *k, check=False)
simctl("install", udid, a.app)
note(event="booted", device=types[0]["name"], tvos=rt["version"], app=info.get("CFBundleShortVersionString"), sites=len(sites))
data = simctl("get_app_container", udid, bid, "data").stdout.strip()
D = f"{data}/Library/Caches/survey"; LOG = f"{data}/Library/Caches/Diagnostics/orbrisa-diag.log"
os.makedirs(D, exist_ok=True)
for f in glob.glob("suites/tvsafari/app/*.js"): shutil.copy(f, D)
json.dump(sites, open(f"{D}/sites.json", "w"), ensure_ascii=False)
open(f"{D}/next", "w").write("0")
simctl("spawn", udid, "defaults", "write", bid, "BrowserWhatsNewShownVersion", "-string", info.get("CFBundleShortVersionString", ""), check=False)
simctl("spawn", udid, "defaults", "write", bid, "BrowserX1MouseEnabled", "-bool", "NO", check=False)
# 두 조건 비교: ab 이면 홀수 조각은 영상을 끄고 돈다(조각마다 같은 사이트).
if a.ab and a.shard % 2: simctl("spawn", udid, "defaults", "write", bid, "MediaPlaybackEnabled", "-bool", "NO")
for kv in filter(None, PREFS.split("+")):
    k, v = kv.split("="); simctl("spawn", udid, "defaults", "write", bid, k, "-bool", v)
note(event="prefs", prefs=PREFS)

rd = lambda p: open(p, errors="replace").read() if os.path.exists(p) else ""
applog = open(f"{OUT}/app.log", "a"); logpos = 0
def pull_log():
    global logpos
    if not os.path.exists(LOG): return
    n = os.path.getsize(LOG)
    if n < logpos:
        applog.write("---- (앱이 로그를 줄였음) ----\n"); logpos = 0
    with open(LOG, "rb") as f:
        f.seek(logpos); b = f.read(); logpos += len(b)
    applog.write(b.decode("utf-8", "replace")); applog.flush()

def procs():
    r = {}
    for l in subprocess.run(["ps", "-axo", "pid=,rss=,%cpu=,comm="], capture_output=True, text=True).stdout.splitlines():
        m = re.match(r"\s*(\d+)\s+(\d+)\s+([\d.]+)\s+(.*)", l)
        if m and udid not in m[4] and "CoreSimulator" not in m[4] and "/Runtimes/" not in m[4]: continue
        if m:
            n = os.path.basename(m[4])
            if n == exe or n.startswith("com.apple.WebKit"):
                r.setdefault(n.replace("com.apple.WebKit.", ""), []).append(round(int(m[2]) / 1024))
    return r

def take(name):
    png = "/tmp/s.png"
    p = simctl("io", udid, "screenshot", "--type=png", png, check=False, timeout=60)
    if p.returncode: note(event="shot-fail", name=name, err=p.stderr[-200:]); return
    im = Image.open(png).convert("RGB")
    page = im.convert("L").crop((0, int(im.height * .16), im.width, im.height)).resize((480, 227))
    hist = page.histogram(); flat = max(sum(hist[i:i + 4]) for i in range(0, 253)) / sum(hist)
    im.resize((960, 540), Image.LANCZOS).save(f"{OUT}/shots/{name}.jpg", quality=68)
    note(shot=name, sd=round(ImageStat.Stat(page).stddev[0], 1), flat=round(flat, 3), rss=procs())

def launch():
    env = dict(os.environ, SIMCTL_CHILD_SURVEY="1")
    p = simctl("launch", udid, bid, "-AppleLanguages", "(ko-KR,en-US)", "-AppleLocale", "ko_KR", check=False, env=env)
    note(event="launch", out=(p.stdout + p.stderr).strip()[-200:]); time.sleep(3)
    return launchd_pid(udid, bid)

pid = launch(); last = ""; changed = time.time(); restarts = 0; tick = 0
LIMIT = START + 80 * 60
while time.time() < LIMIT:
    time.sleep(0.05); tick += 1
    req = f"{D}/shot.req"
    if os.path.exists(req):
        n = rd(req).strip()
        try: os.remove(req)
        except OSError: pass
        if n: take(re.sub(r"[^\w-]", "", n))
        open(f"{D}/shot.ack", "w").write("1")
    if tick % 20: continue
    st = rd(f"{D}/state")
    if st != last: last, changed = st, time.time()
    if tick % 100 == 0: pull_log()
    if st.endswith("done"): break
    alive = False
    try: os.kill(pid, 0); alive = True
    except (OSError, TypeError): pass
    hung = time.time() - changed > 120
    if alive and not hung: continue
    nxt = int(rd(f"{D}/next") or 0); sid = sites[nxt]["id"] if nxt < len(sites) else None
    note(event="app-hang" if alive else "app-crash", id=sid, state=st)
    if alive:
        subprocess.run(["sample", str(pid), "3", "-file", f"{OUT}/hang-{sid}.txt"], capture_output=True, timeout=90)
        take(f"{sid}-hang"); os.kill(pid, signal.SIGKILL)
    pull_log(); restarts += 1
    if restarts > 20: note(event="gave-up"); break
    open(f"{D}/next", "w").write(str(nxt + 1))
    for f in ("state", "shot.req", "shot.ack"):
        if os.path.exists(f"{D}/{f}"): os.remove(f"{D}/{f}")
    time.sleep(2); pid = launch(); last = ""; changed = time.time()
else:
    note(event="time-up", state=last)
time.sleep(4); pull_log()
if os.path.exists(f"{D}/results.jsonl"): shutil.copy(f"{D}/results.jsonl", OUT)
# 크래시 리포트: 종류·예외·앞부분 호출만 남긴다.
rep = []
for f in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/**/*.ips"), recursive=True):
    if os.path.getmtime(f) < START: continue
    try:
        h, _, body = open(f, errors="replace").read().partition("\n"); b = json.loads(body)
        im = b.get("usedImages", []); t = b["threads"][b.get("faultingThread", 0)]
        rep.append(dict(proc=b.get("procName"), time=b.get("captureTime"), exc=b.get("exception"), term=b.get("termination"), asi=b.get("asi"), last=[x.get("symbol") for x in b.get("lastExceptionBacktrace", [])][:14],
                        frames=[f"{im[x['imageIndex']].get('name')}: {x.get('symbol', hex(x.get('imageOffset', 0)))}" for x in t["frames"][:22]]))
    except Exception as e: rep.append(dict(file=os.path.basename(f), error=str(e)[:200]))
json.dump(rep, open(f"{OUT}/crashes.json", "w"), ensure_ascii=False, indent=1)
lg = simctl("spawn", udid, "log", "show", "--style", "compact", "--last", "90m", "--predicate",
            '(process BEGINSWITH "com.apple.WebKit" AND messageType >= 16 AND NOT (eventMessage CONTAINS "nw_")) OR eventMessage CONTAINS "uncaught exception"', check=False, timeout=600).stdout
open(f"{OUT}/webkit-errors.log", "w").write(lg[-3_000_000:])
n = len(rd(f"{OUT}/results.jsonl").splitlines()); note(event="end", results=n, restarts=restarts, crashes=len(rep))
simctl("shutdown", udid, check=False)
sys.exit(0 if n else 1)
