#!/usr/bin/env bash
# 만들 수 없는 시험 문서: 큰 문서와 실제 .hwp 서식(rhwp 의 MIT 표본).
set -euo pipefail
cp "$DIR/prebuilt/seed/3-form.hwp" "$1/form.hwp"
curl -fsSL --retry 6 --retry-delay 20 --retry-all-errors -o "$1/big.hwp" https://raw.githubusercontent.com/edwardkim/rhwp/981ce66b4183b13c1a3b5907e04a8969c8c42034/samples/hwpspec.hwp
get() { curl -fsSL --retry 6 --retry-delay 20 --retry-all-errors -o "$2" "https://raw.githubusercontent.com/edwardkim/rhwp/981ce66b4183b13c1a3b5907e04a8969c8c42034/samples/$1"; }
# 데이터를 고칠 수 있는(OOXML) 차트: chart/세로막대형/묶은세로막대형.hwpx
get chart/%EC%84%B8%EB%A1%9C%EB%A7%89%EB%8C%80%ED%98%95/%EB%AC%B6%EC%9D%80%EC%84%B8%EB%A1%9C%EB%A7%89%EB%8C%80%ED%98%95.hwpx "$1/chart.hwpx"
get hwpx/143E433F503322BD33-ole.hwpx "$1/ole.hwpx"
ls -l "$1"
# 인쇄 시험용 가상 프린터 셋(CUPS 의 ippeveprinter, 맥에 들어 있다). 시뮬레이터는 맥의 네트워크를 그대로 쓴다.
W="$PWD/print-spool"; mkdir -p "$W"
start() { # 이름 포트 형식 [더]
  local name="$1" port="$2" formats="$3"; shift 3
  mkdir -p "$W/$port"
  RUNNER_TRACKING_ID="" nohup ippeveprinter -v -k -d "$W/$port" -p "$port" -f "$formats" "$@" "$name" > "$W/$port.log" 2>&1 &
}
start "TVDev Color" 8631 image/urf,image/pwg-raster,application/pdf -2 -s 120,120
start "TVDev Mono"  8632 image/pwg-raster -s 120
start "TVDev PDF"   8633 application/pdf -s 120,120
# 암호화(ipps)만 받는 프린터 흉내: 스스로 서명한 인증서로 받아 8631 로 넘긴다.
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=printer.invalid" -keyout "$W/tls.key" -out "$W/tls.crt" 2> /dev/null
RUNNER_TRACKING_ID="" nohup python3 "$(dirname "$0")/../../tools/tls_relay.py" 8641 8631 "$W/tls.crt" "$W/tls.key" > "$W/8641.log" 2>&1 &
sleep 3; tail -n 3 "$W"/*.log || true
