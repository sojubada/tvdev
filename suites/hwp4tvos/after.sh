#!/usr/bin/env bash
# 가상 프린터가 받은 파일을 작은 그림으로 바꿔 결과에 넣는다.
set -uo pipefail
mkdir -p "$1/print"
cp print-spool/*.log "$1/print/" 2>/dev/null
.venv/bin/python tools/print_pages.py print-spool "$1/print"
for f in $(find print-spool -name '*.pdf'); do sips -s format png --resampleWidth 800 "$f" --out "$1/print/$(basename "$f" .pdf).png" > /dev/null; done
pkill -f 'tls_relay.py 8641' || true
pkill -f 'ippeveprinter.*TVDev' || true
ls -l "$1/print"
