#!/usr/bin/env bash
# 실행 번호의 결과를 results/ 로 받는다: fetch.sh 소유자/저장소 번호
set -euo pipefail
D="$(dirname "$0")/../results/$2"; mkdir -p "$D"
gh api "repos/$1/actions/runs/$2/artifacts" --jq '.artifacts[]|"\(.id) \(.name)"' | while read -r i n; do
  gh api "repos/$1/actions/artifacts/$i/zip" > "$D/$n.zip"; mkdir -p "$D/$n"; unzip -qo "$D/$n.zip" -d "$D/$n"; rm "$D/$n.zip"; done
find "$D" -type f
