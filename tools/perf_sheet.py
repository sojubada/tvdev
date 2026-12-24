#!/usr/bin/env python3
"""시험 시트에 5~7단계 성능평가 탭을 넣고, 시뮬레이터 결과(suite.json)로 채운다.

python3 tools/perf_sheet.py 원본.xlsx 새파일.xlsx [suite.json ...]   (뒤에 준 결과가 앞의 것을 덮는다)
"""
import json, sys
from openpyxl import load_workbook
from openpyxl.formatting.rule import CellIsRule
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.worksheet.datavalidation import DataValidation
from perf_items import items

TAB, LOG = "5~7단계·인쇄 성능평가", "성능 측정값"
FONT, HEAD = Font(name="Arial", size=10), PatternFill("solid", fgColor="F3F3F3")
WRAP = Alignment(vertical="top", wrap_text=True)
COLORS = {"통과": "C6EFCE", "실패": "FFC7CE", "보류": "FFEB9C", "미확인": "EDEDED"}


def verdict(r):
    return "미확인" if r is None else "보류" if r["hold"] else "통과" if r["ok"] else "실패"


def memo(r):
    if r is None:
        return None
    bad = [c["text"] for c in r["checks"] if not c["ok"]] + ([r["stopped"]] if r["stopped"] else [])
    return r.get("memo") or "\n".join(bad + [c["text"][2:] for c in r["checks"] if c["ok"] and c["text"].startswith("· ")]) or None


def table(ws, head, rows, widths):
    for r in [head, *rows]:
        ws.append(r)
    for row in ws.iter_rows():
        for c in row:
            c.font, c.alignment = FONT, WRAP
            if c.row == 1:
                c.fill = HEAD
    for i, w in enumerate(widths):
        ws.column_dimensions[chr(65 + i)].width = w
    ws.auto_filter.ref = ws.dimensions


def main(src, dst, *files):
    got = {}
    for f in files:
        got |= {r["n"]: r for r in json.load(open(f))["rows"]}
    wb = load_workbook(src)
    for t in (TAB, LOG, "5~7단계 성능평가"):
        if t in wb.sheetnames:
            del wb[t]
    old = wb.worksheets[0]
    for row in old.iter_rows(min_row=2):                 # 1~148 은 다시 시험한 것만 고친다(보류는 그대로)
        r = got.get(row[0].value)
        if r and row[5].value != "보류":
            row[5].value = verdict(r)
            if not r["ok"]:
                row[6].value = memo(r)
    ws, log = wb.create_sheet(TAB, 1), wb.create_sheet(LOG, 2)
    rows, times = [], []
    for x in items():
        r = got.get(x["n"])
        p = r.get("perf", []) if r else []
        worst = max(p, key=lambda q: q["ms"] / q["limit"], default=None)
        rows.append([x["n"], x["group"], x["name"], x["how"], x["want"], verdict(r), worst and worst["ms"], worst and worst["limit"],
                     max((q["mb"] for q in p), default=None), memo(r), x["ids"], x["stage"]])
        times += [[x["n"], x["name"], q["name"], q["ms"], q["limit"], "기준 안" if q["ms"] <= q["limit"] else "기준 넘음", q["mb"]] for q in p]
    table(ws, ["번호", "구분", "기능", "조작 방법", "기대 결과", "결과", "측정(ms)", "기준(ms)", "메모리(MB)", "메모", "기능 번호", "단계"], rows,
          [6, 10, 26, 48, 44, 9, 10, 10, 11, 60, 18, 9])
    ws.freeze_panes = "D2"
    pick = DataValidation(type="list", formula1='"통과,실패,보류,미확인"', allow_blank=True)
    ws.add_data_validation(pick)
    pick.add(f"F2:F{len(rows) + 1}")
    for k, c in COLORS.items():
        ws.conditional_formatting.add(f"F2:F{len(rows) + 1}", CellIsRule(operator="equal", formula=[f'"{k}"'], fill=PatternFill("solid", bgColor=c)))
    table(log, ["번호", "기능", "잰 동작", "측정(ms)", "기준(ms)", "판정", "메모리(MB)"], times, [6, 28, 36, 10, 10, 10, 11])
    log.freeze_panes = "A2"
    wb.save(dst)
    n = {k: sum(r[5] == k for r in rows) for k in COLORS}
    print(f"성능평가 {len(rows)}항목 {n} · 잰 동작 {len(times)}개, 기준 넘음 {sum(t[5] != '기준 안' for t in times)}")


if __name__ == "__main__":
    main(*sys.argv[1:])
