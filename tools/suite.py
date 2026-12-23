#!/usr/bin/env python3
"""macOS 전용: 앱 안에서 도는 시험(suites/<앱>)을 시뮬레이터에서 끝까지 돌리고 결과를 모은다.

앱이 죽거나 멈추면 그 번호를 '앱 종료/멈춤'으로 적고 다시 띄워 다음 번호부터 잇는다.
"""
import argparse, base64, glob, http.server, json, os, plistlib, posixpath, re, shutil, socketserver, subprocess, sys, threading, time
from urllib.parse import quote, unquote, urlparse
from xml.sax.saxutils import escape
from tvsim import launchd_pid, pick_device, sh, simctl


class Dav:
    """127.0.0.1 에서만 듣는 작은 WebDAV. 조종 포트(+1)의 /down·/up 으로 끊고 잇는다."""

    def __init__(self, root, port):
        self.root, self.port, self.srv = root, port, None
        os.makedirs(f"{root}/dav", exist_ok=True)
        dav = self

        class Control(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                (dav.down if self.path == "/down" else dav.up)()
                self.send_response(200); self.send_header("Content-Length", "0"); self.end_headers()

            def log_message(self, *a): pass

        self.control = self._serve(port + 1, Control)
        self.up()

    @staticmethod
    def _serve(port, handler):
        class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
            daemon_threads = True
            allow_reuse_address = True
        s = Server(("127.0.0.1", port), handler)
        threading.Thread(target=s.serve_forever, kwargs={"poll_interval": .05}, daemon=True).start()
        return s

    def down(self):
        if self.srv:
            self.srv.shutdown(); self.srv.server_close(); self.srv = None

    def up(self):
        if self.srv:
            return
        root = self.root
        auth = "Basic " + base64.b64encode(b"tester:tester").decode()

        class Handler(http.server.BaseHTTPRequestHandler):
            def path_of(self, url):
                p = posixpath.normpath(unquote(urlparse(url).path))
                return (p, root + p) if p == "/dav" or p.startswith("/dav/") else (p, None)

            def reply(self, code, body=b"", kind="text/plain"):
                self.send_response(code)
                self.send_header("Content-Length", str(len(body))); self.send_header("Content-Type", kind)
                self.send_header("Cache-Control", "no-store"); self.end_headers()
                if self.command != "HEAD":
                    self.wfile.write(body)

            def body(self):
                if "chunked" in self.headers.get("Transfer-Encoding", "").lower():
                    out = b""
                    while n := int(self.rfile.readline().split(b";")[0], 16):
                        out += self.rfile.read(n); self.rfile.readline()
                    self.rfile.readline()
                    return out
                return self.rfile.read(int(self.headers.get("Content-Length") or 0))

            def do_ANY(self):
                data = self.body()
                url, f = self.path_of(self.path)
                m = self.command
                if m not in ("GET", "HEAD") and self.headers.get("Authorization") != auth:
                    return self.reply(401)
                if f is None:
                    return self.reply(404)
                if m == "PROPFIND":
                    if not os.path.exists(f):
                        return self.reply(404)
                    rows = [(url, f)]
                    if os.path.isdir(f) and self.headers.get("Depth") != "0":
                        rows += [(f"{url}/{n}", f"{f}/{n}") for n in sorted(os.listdir(f))]
                    x = '<?xml version="1.0" encoding="utf-8"?><D:multistatus xmlns:D="DAV:">'
                    for u, q in rows:
                        d = os.path.isdir(q); st = os.stat(q)
                        x += (f"<D:response><D:href>{escape(quote(u))}{'/' if d else ''}</D:href><D:propstat><D:prop>"
                              f"<D:displayname>{escape(os.path.basename(q))}</D:displayname>"
                              f"<D:resourcetype>{'<D:collection/>' if d else ''}</D:resourcetype>"
                              + ("" if d else f"<D:getcontentlength>{st.st_size}</D:getcontentlength>")
                              + f"<D:getlastmodified>{self.date_time_string(st.st_mtime)}</D:getlastmodified>"
                              "</D:prop><D:status>HTTP/1.1 200 OK</D:status></D:propstat></D:response>")
                    return self.reply(207, (x + "</D:multistatus>").encode(), "application/xml; charset=utf-8")
                if m in ("GET", "HEAD"):
                    return self.reply(200, open(f, "rb").read(), "application/octet-stream") if os.path.isfile(f) else self.reply(404)
                if m == "PUT":
                    new = not os.path.exists(f)
                    with open(f, "wb") as o:
                        o.write(data)
                    return self.reply(201 if new else 204)
                if m == "MKCOL":
                    if os.path.exists(f):
                        return self.reply(405)
                    os.mkdir(f); return self.reply(201)
                if not os.path.exists(f):
                    return self.reply(404)
                if m == "DELETE":
                    shutil.rmtree(f) if os.path.isdir(f) else os.remove(f)
                    return self.reply(204)
                if m in ("MOVE", "COPY"):
                    _, to = self.path_of(self.headers.get("Destination", ""))
                    if to is None:
                        return self.reply(400)
                    had = os.path.exists(to)
                    if had and self.headers.get("Overwrite", "T") == "F":
                        return self.reply(412)
                    os.replace(f, to) if m == "MOVE" else shutil.copyfile(f, to)
                    return self.reply(204 if had else 201)
                self.reply(405)

            do_GET = do_HEAD = do_PUT = do_DELETE = do_PROPFIND = do_MKCOL = do_MOVE = do_COPY = do_ANY

            def log_message(self, *a): pass

        for _ in range(40):
            try:
                self.srv = self._serve(self.port, Handler); return
            except OSError:
                time.sleep(.1)
        raise RuntimeError("시험용 NAS 포트를 열지 못함")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app", required=True); ap.add_argument("--fixtures", required=True)
    ap.add_argument("--out", default="out"); ap.add_argument("--runtime", default="")
    ap.add_argument("--only", default="", help="번호를 쉼표로"); ap.add_argument("--stall", type=int, default=240)
    ap.add_argument("--minutes", type=int, default=75)
    a = ap.parse_args()
    out = os.path.abspath(a.out); os.makedirs(out, exist_ok=True)
    info = plistlib.load(open(f"{a.app}/Info.plist", "rb"))
    bid, exe = info["CFBundleIdentifier"], info["CFBundleExecutable"]
    t0 = time.time()
    udid, dev, rt = pick_device(a.runtime)
    data, note = None, []
    try:
        simctl("bootstatus", udid, "-b", timeout=900)
        simctl("install", udid, a.app)
        data = simctl("get_app_container", udid, bid, "data").stdout.strip()
        res = f"{data}/Library/Suite/results"
        os.makedirs(res)
        shutil.copytree(a.fixtures, f"{data}/Library/Suite/fixtures")
        dav = Dav(f"{out}/nas", 18080)
        args = ["-tvdev.suite", "YES", "-tvdev.dav", "http://127.0.0.1:18080/dav"] + (["-tvdev.only", a.only] if a.only else [])

        def launch():
            simctl("launch", f"--stdout={out}/stdout.log", f"--stderr={out}/stderr.log", udid, bid, *args)
            time.sleep(4)

        def current():
            try:
                return int(open(f"{res}/current").read())
            except (OSError, ValueError):
                return None

        launch()
        seen, moved, idle = set(), time.time(), 0
        while time.time() - t0 < a.minutes * 60:
            time.sleep(2)
            if os.path.exists(f"{res}/done"):
                note.append("끝까지 돌았음"); break
            now = {os.path.basename(f)[:-5] for f in glob.glob(f"{res}/*.json")}
            for n in sorted(now - seen, key=int):
                r = json.load(open(f"{res}/{n}.json"))
                bad = [c["text"] for c in r["checks"] if not c["ok"]] + ([r["stopped"]] if r["stopped"] else [])
                print(f"{'보류' if r['hold'] else '통과' if r['ok'] else '실패'} {n} ({r['ms']}ms) {' / '.join(bad)}", flush=True)
            if now != seen:
                seen, moved, idle = now, time.time(), 0
            alive = launchd_pid(udid, bid)
            if alive and time.time() - moved < a.stall:
                continue
            n = current()
            why = "앱이 멈춤" if alive else "앱이 종료됨"
            simctl("io", udid, "screenshot", f"{out}/stop-{n}-{int(time.time())}.png", check=False)
            if alive:
                sh("sample", str(alive), "3", "-file", f"{out}/sample-{n}.txt", check=False)
                simctl("terminate", udid, bid, check=False)
            dav.up()
            print(f"::warning::{n}번에서 {why}", flush=True)
            if n is None or str(n) in seen:
                idle += 1
                if idle > 2:
                    note.append(f"{n}번 뒤로 나아가지 않음"); break
            else:
                json.dump(dict(n=n, ok=False, hold="", stopped=why, checks=[], ms=0, where="", died=True), open(f"{res}/{n}.json", "w"), ensure_ascii=False)
            moved = time.time()
            launch()
        else:
            note.append("시간이 다 됨")
    finally:
        time.sleep(2)
        if data:
            shutil.copytree(f"{data}/Library/Suite/results", f"{out}/results", dirs_exist_ok=True)
            for d in ("Diag", "Saved", "Export"):
                if os.path.isdir(f"{data}/Library/Caches/{d}"):
                    shutil.copytree(f"{data}/Library/Caches/{d}", f"{out}/{d}", dirs_exist_ok=True)
        for f in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/**/*.ips"), recursive=True):
            if os.path.getmtime(f) >= t0 and os.path.basename(f).startswith(exe):
                shutil.copy(f, out)
        simctl("shutdown", udid, check=False); simctl("delete", udid, check=False)
    rows = [json.load(open(f)) for f in glob.glob(f"{out}/results/*.json")]
    rows.sort(key=lambda r: r["n"])
    ok = sum(r["ok"] and not r["hold"] for r in rows); hold = sum(bool(r["hold"]) for r in rows)
    json.dump(dict(device=dev, tvos=rt, note=note, minutes=round((time.time() - t0) / 60, 1), rows=rows), open(f"{out}/suite.json", "w"), ensure_ascii=False, indent=1)
    line = f"{dev}, tvOS {rt} — {len(rows)}개: 통과 {ok}, 보류 {hold}, 확인 필요 {len(rows) - ok - hold} ({', '.join(note)})"
    print(line)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        open(os.environ["GITHUB_STEP_SUMMARY"], "a").write(f"## 시험표\n\n{line}\n")


if __name__ == "__main__":
    sys.exit(main())
