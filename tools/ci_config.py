"""apps/<이름>.json → GITHUB_OUTPUT 줄."""
import json, os, re, sys
name = sys.argv[1]
assert re.fullmatch(r"[A-Za-z0-9_.-]+", name), "앱 이름 형식 오류"
c = json.load(open(f"apps/{name}.json"))
d = os.path.normpath(os.path.join("target", c.get("path", ""))) if c.get("repo") else c["path"]
ent = c.get("entitlements")
for k, v in dict(repo=c.get("repo", ""), ref=c.get("ref", "main"), dir=d, scheme=c["scheme"], prebuild=c.get("prebuild", ""), cache_files=c.get("cache_files", ""),
                 entitlements=os.path.join(d, ent) if ent else "").items():
    assert "\n" not in v
    print(f"{k}={v}")
