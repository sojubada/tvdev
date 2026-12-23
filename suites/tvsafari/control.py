"""대조군: 같은 사이트를 최신 WebKit(Playwright)으로 연다. 서버 쪽 차단과 앱·엔진 문제를 가르는 데 쓴다."""
import asyncio, json, os, re, sys
from playwright.async_api import async_playwright
def ids(spec):
    r = set()
    for p in spec.split(","):
        lo, _, hi = p.partition("-"); r |= set(range(int(lo), int(hi or lo) + 1))
    return r
S = [s for s in json.load(open("suites/tvsafari/sites.json")) if s["id"] in ids(sys.argv[1])]
os.makedirs("control/shots", exist_ok=True)
UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Safari/605.1.15"
PROBE = open("suites/tvsafari/app/survey_probe.js").read(); INIT = open("suites/tvsafari/app/survey_start.js").read()
async def one(b, s, out):
    r = dict(id=s["id"], url=s["url"])
    c = await b.new_context(user_agent=UA, viewport=dict(width=1280, height=720), locale="ko-KR", timezone_id="Asia/Seoul", ignore_https_errors=False)
    try:
        await c.add_init_script(INIT); p = await c.new_page()
        for scheme in ("https://", "https://", "http://"):
            try:
                resp = await p.goto(scheme + s["url"], wait_until="domcontentloaded", timeout=30000)
                r["status"] = resp.status if resp else None; r.pop("error", None); break
            except Exception as e: r["error"] = str(e).split("\n")[0][:200]
        await p.wait_for_timeout(6000)
        try: r["a"] = json.loads(await asyncio.wait_for(p.evaluate(PROBE), 10))
        except Exception as e: r["probe"] = str(e)[:150]
        try: await p.screenshot(path=f"control/shots/{s['id']}.jpg", type="jpeg", quality=50, timeout=10000)
        except Exception as e: r["shot"] = str(e)[:80]
    except Exception as e: r["error"] = str(e)[:200]
    finally:
        try: await asyncio.wait_for(c.close(), 10)
        except Exception: pass
    out.write(json.dumps(r, ensure_ascii=False) + "\n"); out.flush(); print(s["id"], s["url"], r.get("status"), r.get("error", ""), flush=True)
async def main():
    async with async_playwright() as pw:
        b = await pw.webkit.launch(); q = asyncio.Semaphore(4); out = open("control/results.jsonl", "w")
        async def go(s):
            async with q:
                try: await asyncio.wait_for(one(b, s, out), 110)
                except Exception as e: out.write(json.dumps(dict(id=s["id"], url=s["url"], error="timeout " + str(e))) + "\n")
        await asyncio.gather(*[go(s) for s in S])
asyncio.run(main())
