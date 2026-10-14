#!/bin/sh
# Builds toxxi and its dependencies for one Android ABI into app/src/main/jniLibs.
#
# Usage: build-native.sh ABI
#
# Needs ANDROID_NDK_HOME, cargo with the ABI's Rust target, LIBCLANG_PATH, pkg-config, and
# TOXCORE_ANDROID with a static toxcore for each ABI (TOXCORE_ANDROID/arm64-v8a, ...).
# Everything is built in BUILD_DIR, by default ~/.cache/toxxi-android.
set -eu

ABI=$1
API=26
case $ABI in
  arm64-v8a) TARGET=aarch64-linux-android ;;
  x86_64) TARGET=x86_64-linux-android ;;
  *) echo "unknown ABI: $ABI" >&2 && exit 1 ;;
esac

HERE=$(cd "$(dirname "$0")" && pwd)
BUILD_DIR=${BUILD_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/toxxi-android}
BUILD=$BUILD_DIR/$ABI
PREFIX=$(readlink -f "$TOXCORE_ANDROID/$ABI")
[ -d "$PREFIX" ] || { echo "missing toxcore build for $ABI in $TOXCORE_ANDROID" >&2 && exit 1; }
JNILIBS=$HERE/app/src/main/jniLibs/$ABI
NDK=$ANDROID_NDK_HOME
TOOLCHAIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64

export CC=$TOOLCHAIN/bin/$TARGET$API-clang
export CXX=$TOOLCHAIN/bin/$TARGET$API-clang++
export AR=$TOOLCHAIN/bin/llvm-ar
export RANLIB=$TOOLCHAIN/bin/llvm-ranlib
export STRIP=$TOOLCHAIN/bin/llvm-strip
export CFLAGS="-O2 -fPIC"
export PKG_CONFIG_LIBDIR=$PREFIX/lib/pkgconfig
export PKG_CONFIG_PATH=$PKG_CONFIG_LIBDIR

mkdir -p "$BUILD" "$JNILIBS"

if [ "$(cat "$BUILD/toxcore-prefix" 2>/dev/null)" != "$PREFIX" ]; then
  # A different toxcore needs new tox-sys bindings: Cargo doesn't see new headers.
  CARGO_TARGET_DIR="$BUILD_DIR/target" cargo clean --manifest-path "$HERE/Cargo.toml" --release \
    --target "$TARGET" -p tox-sys
  echo "$PREFIX" >"$BUILD/toxcore-prefix"
fi

# Target-specific Cargo environment variable prefix (for example CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER).
CARGO_TARGET=$(echo "$TARGET" | tr a-z- A-Z_)
env \
  "CARGO_TARGET_${CARGO_TARGET}_LINKER=$CC" \
  "CARGO_TARGET_${CARGO_TARGET}_RUSTFLAGS=-C link-arg=-Wl,-z,max-page-size=16384" \
  "CC_$TARGET=$CC" "AR_$TARGET=$AR" \
  "BINDGEN_EXTRA_CLANG_ARGS_$TARGET=--target=$TARGET$API --sysroot=$TOOLCHAIN/sysroot -I$PREFIX/include" \
  PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_ALL_STATIC=1 CARGO_TARGET_DIR="$BUILD_DIR/target" \
  cargo build --manifest-path "$HERE/Cargo.toml" --release --target "$TARGET"
"$STRIP" -o "$JNILIBS/libtoxxi_android.so" "$BUILD_DIR/target/$TARGET/release/libtoxxi_android.so"
