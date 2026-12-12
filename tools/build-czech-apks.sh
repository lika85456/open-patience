#!/usr/bin/env bash
# Fast local signed release APK builder for the Czech fork.
# Produces Obtainium-named per-ABI APKs in build/czech-release/.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

FLUTTER_BIN="${FLUTTER_BIN:-$HOME/.local/share/flutter-3.47.5/bin/flutter}"
if [ ! -x "$FLUTTER_BIN" ]; then
  FLUTTER_BIN="$(command -v flutter || true)"
fi
if [ -z "$FLUTTER_BIN" ] || [ ! -x "$FLUTTER_BIN" ]; then
  echo "error: flutter binary not found (checked \$FLUTTER_BIN and PATH)" >&2
  exit 1
fi

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$ANDROID_HOME}"
if [ ! -d "$ANDROID_HOME" ]; then
  echo "error: Android SDK not found at $ANDROID_HOME" >&2
  exit 1
fi

KEY_PROPS="${CZECH_KEY_PROPERTIES:-$HOME/.config/open-patience/key.properties}"
if [ ! -f "$KEY_PROPS" ]; then
  echo "error: signing config not found at $KEY_PROPS" >&2
  exit 1
fi

CREATED_LINK=0
cleanup() {
  if [ "$CREATED_LINK" -eq 1 ]; then
    rm -f "$REPO_ROOT/android/key.properties"
  fi
}
trap cleanup EXIT

if [ ! -e "$REPO_ROOT/android/key.properties" ]; then
  ln -s "$KEY_PROPS" "$REPO_ROOT/android/key.properties"
  CREATED_LINK=1
fi

run_build() {
  if [ -z "${JAVA_HOME:-}" ] && command -v java >/dev/null 2>&1; then
    export JAVA_HOME
    JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
  fi
  "$FLUTTER_BIN" pub get
  "$FLUTTER_BIN" build apk --release --flavor production --split-per-abi
}

if command -v nix >/dev/null 2>&1; then
  # Android NDK's prebuilt clang links against libz.so.1, which NixOS does not
  # put on the global library path unless provided explicitly.
  ZLIB_LIB="$(nix build --no-link --print-out-paths nixpkgs#zlib.out 2>/dev/null || true)/lib"
  if [ -d "$ZLIB_LIB" ]; then
    export LD_LIBRARY_PATH="${ZLIB_LIB}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  fi
fi

if command -v java >/dev/null 2>&1 && java -version 2>&1 | grep -qE '"(17|21)\.'; then
  run_build
elif command -v nix >/dev/null 2>&1; then
  nix shell nixpkgs#jdk21 -c bash -c '
    set -euo pipefail
    export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
    "$1" pub get
    "$1" build apk --release --flavor production --split-per-abi
  ' _ "$FLUTTER_BIN"
else
  echo "error: JDK 17 or 21 is required (Gradle 8.14 rejects newer JDKs)" >&2
  exit 1
fi

OUT_DIR="$REPO_ROOT/build/czech-release"
mkdir -p "$OUT_DIR"
for abi in arm64-v8a armeabi-v7a x86_64; do
  cp "$REPO_ROOT/build/app/outputs/flutter-apk/app-${abi}-production-release.apk" \
     "$OUT_DIR/open-patience-czech-${abi}.apk"
done

APKSIGNER="$(find "$ANDROID_HOME/build-tools" -maxdepth 2 -name apksigner 2>/dev/null | sort -V | tail -n1 || true)"
if [ -n "$APKSIGNER" ]; then
  if command -v java >/dev/null 2>&1; then
    "$APKSIGNER" verify --print-certs "$OUT_DIR/open-patience-czech-arm64-v8a.apk" | grep -E "Signer #1 certificate (DN|SHA-256)"
  elif command -v nix >/dev/null 2>&1; then
    nix shell nixpkgs#jdk21 -c "$APKSIGNER" verify --print-certs "$OUT_DIR/open-patience-czech-arm64-v8a.apk" | grep -E "Signer #1 certificate (DN|SHA-256)"
  fi
fi

ls -lh "$OUT_DIR"/open-patience-czech-*.apk
