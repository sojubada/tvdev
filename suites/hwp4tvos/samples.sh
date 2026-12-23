#!/usr/bin/env bash
# 만들 수 없는 시험 문서: 큰 문서와 실제 .hwp 서식(rhwp 의 MIT 표본).
set -euo pipefail
cp "$DIR/prebuilt/seed/3-form.hwp" "$1/form.hwp"
curl -fsSL --retry 3 -o "$1/big.hwp" https://raw.githubusercontent.com/edwardkim/rhwp/981ce66b4183b13c1a3b5907e04a8969c8c42034/samples/hwpspec.hwp
get() { curl -fsSL --retry 3 -o "$2" "https://raw.githubusercontent.com/edwardkim/rhwp/981ce66b4183b13c1a3b5907e04a8969c8c42034/samples/$1"; }
# 데이터를 고칠 수 있는(OOXML) 차트: chart/세로막대형/묶은세로막대형.hwpx
get chart/%EC%84%B8%EB%A1%9C%EB%A7%89%EB%8C%80%ED%98%95/%EB%AC%B6%EC%9D%80%EC%84%B8%EB%A1%9C%EB%A7%89%EB%8C%80%ED%98%95.hwpx "$1/chart.hwpx"
get hwpx/143E433F503322BD33-ole.hwpx "$1/ole.hwpx"
ls -l "$1"
