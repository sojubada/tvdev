"""TVDevPerf*.swift 의 item(…) 줄에서 성능평가 항목(번호·기능 ID·구분·기능·조작·기대)을 읽는다."""
import glob, os, re

HERE = os.path.dirname(os.path.abspath(__file__))


def items(app="hwp4tvos"):
    out = []
    for f in sorted(glob.glob(f"{HERE}/../suites/{app}/app/TVDevPerf[0-9].swift")):
        for m in re.finditer(r'^\s+item\((\d+), "([^"]*)", "([^"]*)", "([^"]*)", "([^"]*)", "([^"]*)"\)', open(f).read(), re.M):
            n = int(m[1])
            out.append(dict(n=n, ids=m[2], group=m[3], name=m[4], how=m[5].replace("\\\\", "\\"), want=m[6],
                            stage={5: "5단계", 6: "6단계", 7: "7단계", 9: "추가"}.get(n // 100, "5~7단계")))
    return sorted(out, key=lambda x: x["n"])


if __name__ == "__main__":
    rows = items()
    print(len(rows), "항목", len({r["n"] for r in rows}), "번호")
