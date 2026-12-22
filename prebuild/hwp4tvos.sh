#!/usr/bin/env bash
# HWP4tvOS 의 rhwp 엔진(.a)과 표본 문서를 준비한다. 원본 저장소는 고치지 않는다(받아 온 사본 안에서만 작업).
# 인자: sim | device.  산출물은 $DIR/prebuilt 에 두고 캐시된다.
set -euo pipefail
cd "$DIR"
OUT=vendor/rhwp/target/aarch64-apple-tvos/release     # project.yml 이 보는 자리
if [ ! -s prebuilt/librhwp_native_ffi.a ]; then
  rustup toolchain install nightly --component rust-src --profile minimal
  if [ "$1" = sim ]; then T=aarch64-apple-tvos-sim; SDK=appletvsimulator; MIN=-mtvos-simulator-version-min=16.0
  else T=aarch64-apple-tvos; SDK=appletvos; MIN=-mtvos-version-min=16.0; fi
  bash rust/vendor-rhwp.sh
  mkdir -p prebuilt/seed
  # 표본: 이름 순서가 앱 목록 순서가 된다. 없는 표본은 여기서 멈춘다.
  S=vendor/rhwp/samples
  cp "$S/20250130-hongbo.hwp" prebuilt/seed/1-hongbo.hwp
  cp "$S/SO-SUEOP.hwpx"       prebuilt/seed/2-sueop.hwpx
  cp "$S/form-01.hwp"         prebuilt/seed/3-form.hwp
  cp "$S/exam_kor.hwp"        prebuilt/seed/4-exam.hwp
  U=${T//-/_}; R="$(xcrun --sdk $SDK --show-sdk-path)"
  export SDKROOT="$R" CARGO_TARGET_DIR="$HOME/cargo-$1"
  export "CC_$U=$(xcrun --sdk $SDK --find clang)" "AR_$U=$(xcrun --sdk $SDK --find ar)" "CFLAGS_$U=-arch arm64 -isysroot $R $MIN"
  cargo +nightly build --release --manifest-path vendor/rhwp/bindings/Native/Cargo.toml --target "$T" -Z build-std=std,panic_abort
  cp "$CARGO_TARGET_DIR/$T/release/librhwp_native_ffi.a" prebuilt/
fi
mkdir -p "$OUT" && cp prebuilt/librhwp_native_ffi.a "$OUT/"
nm -gU "$OUT/librhwp_native_ffi.a" > /tmp/syms.txt 2>/dev/null || true
grep -q ' T _rhwp_session_open$' /tmp/syms.txt || { echo "::error::엔진 심볼 rhwp_session_open 없음"; exit 1; }
bash scripts/fetch-fonts.sh Fonts
ls -lh prebuilt prebuilt/seed
