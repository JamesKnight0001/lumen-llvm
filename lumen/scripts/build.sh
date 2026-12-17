#!/usr/bin/env bash
# Configure + build only what Lumen needs: clang + lld + llvm-ar (+ llc), X86;AArch64 targets, Release.
# Slim on purpose - we do not build the full LLVM tool/test surface.
set -euo pipefail

LUMEN_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$LUMEN_DIR"

if [ -d "$LUMEN_DIR/../llvm" ]; then
  LLVM_SRC="$LUMEN_DIR/../llvm"
elif [ -d "$LUMEN_DIR/llvm-project/llvm" ]; then
  LLVM_SRC="$LUMEN_DIR/llvm-project/llvm"
else
  echo "error: LLVM source directory not found at $LUMEN_DIR/../llvm or $LUMEN_DIR/llvm-project/llvm" >&2
  exit 1
fi

BUILD_DIR="${LUMEN_LLVM_BUILD:-build}"
TARGETS="${LUMEN_LLVM_TARGETS:-X86;AArch64}"

CMAKE_EXTRA_ARGS=()
if [ "$(uname -s)" = "Linux" ]; then
  # Avoid tying bundled Linux clang/lld to distro-specific libz/libzstd/libxml2 versions.
  CMAKE_EXTRA_ARGS+=(
    -DLLVM_ENABLE_ZLIB=OFF
    -DLLVM_ENABLE_ZSTD=OFF
    -DLLVM_ENABLE_LIBXML2=OFF
  )
fi
if [ "${LUMEN_USE_CCACHE:-0}" = "1" ]; then
  if command -v sccache >/dev/null 2>&1; then
    CMAKE_EXTRA_ARGS+=(-DCMAKE_C_COMPILER_LAUNCHER=sccache -DCMAKE_CXX_COMPILER_LAUNCHER=sccache)
  elif command -v ccache >/dev/null 2>&1; then
    CMAKE_EXTRA_ARGS+=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
  fi
fi
if [ -n "${LUMEN_CMAKE_ARGS:-}" ]; then
  read -r -a extra <<< "$LUMEN_CMAKE_ARGS"
  CMAKE_EXTRA_ARGS+=("${extra[@]}")
fi

cmake -S "$LLVM_SRC" -B "$BUILD_DIR" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DLLVM_ENABLE_PROJECTS="clang;lld" \
  -DLLVM_TARGETS_TO_BUILD="$TARGETS" \
  -DLLVM_ENABLE_ASSERTIONS=OFF \
  -DLLVM_INCLUDE_TESTS=OFF \
  -DLLVM_INCLUDE_BENCHMARKS=OFF \
  "${CMAKE_EXTRA_ARGS[@]+"${CMAKE_EXTRA_ARGS[@]}"}"

# build the binaries Lumen drives. llc also exercises the Lumen GC strategy +
# triple patches, so it doubles as the patch-validation target.
ninja -C "$BUILD_DIR" llc clang lld llvm-ar
echo "built: $BUILD_DIR/bin/{llc,clang,lld,llvm-ar}"

# smoke-test the Lumen-specific patches lowered cleanly without triggering SIGPIPE
run_llc_test() {
  local ir="$1" label="$2" lines="${3:-8}"
  [ -f "$ir" ] || return 0
  echo "verifying $label ($ir)..."
  local asm
  asm="$("$BUILD_DIR/bin/llc" "$ir" -o -)"
  printf '%s\n' "$asm" | head -n "$lines"
}

case ";$TARGETS;" in
  *";X86;"*)
    run_llc_test tests/lumen_gc_triple.ll 'gc "lumen" + x86_64 lumen triple' 5
    run_llc_test tests/lumen_systems_driver.ll 'fastcc i48 + volatile MMIO + port I/O asm under gc "lumen"' 12
    run_llc_test tests/lumen_linux_x86_64.ll 'x86_64-lumen-linux-gnu + SysV ABI + gc "lumen"' 12
    ;;
esac

case ";$TARGETS;" in
  *";AArch64;"*)
    run_llc_test tests/lumen_linux_aarch64.ll 'aarch64-lumen-linux-gnu + AAPCS64 ABI + gc "lumen"' 12
    ;;
esac
