#!/usr/bin/env bash
# DIR·SCHEME 환경변수로 받은 앱을 빌드하고 .app 경로를 app-path.txt 에 남긴다.
set -euo pipefail
R="$PWD"
if [ "$1" = sim ]; then SDK=appletvsimulator; DEST='generic/platform=tvOS Simulator'; else SDK=appletvos; DEST='generic/platform=tvOS'; fi
cd "$DIR"
[ -f project.yml ] && xcodegen generate -q
P=$(ls -d ./*.xcodeproj | head -1)
xcodebuild -project "$P" -scheme "$SCHEME" -configuration Release -sdk "$SDK" -destination "$DEST" \
  -derivedDataPath "$R/build-$1" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build > "$R/build.log" 2>&1 || {
    grep -E "error:" "$R/build.log" | sort -u | head -40 | sed 's/^/::error::/'; tail -30 "$R/build.log"; exit 1; }
cd "$R"
find "build-$1/Build/Products/Release-$SDK" -maxdepth 1 -name '*.app' | head -1 > app-path.txt
[ -s app-path.txt ] || { echo "::error::.app 이 만들어지지 않음"; exit 1; }
cat app-path.txt
