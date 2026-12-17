# Lumen tooling (in the fork)

This directory holds the Lumen-specific tooling for the **lumen-llvm** fork of
`llvm/llvm-project`. The LLVM source here is the real thing and the two Lumen
patches are already applied in place as commits on `main`:

- `gc "lumen"` strategy &mdash; `llvm/lib/IR/BuiltinGCs.cpp`
- the `lumen` triple vendor (`x86_64-lumen-windows-gnu`, `x86_64-lumen-linux-gnu`,
  `aarch64-lumen-linux-gnu`) &mdash; `llvm/lib/TargetParser/Triple.cpp`,
  `llvm/include/llvm/TargetParser/Triple.h`

So there is no `fetch.sh` step (the source is the repo). Just build and bundle:

```sh
bash lumen/scripts/build.sh    # cmake + ninja: clang lld llvm-ar llc (X86;AArch64, Release)
bash lumen/scripts/bundle.sh   # package Windows .zip or Linux .tar.gz bundle (+ .sha256)
```

`lumen/scripts/build.sh` configures `cmake -S llvm -B lumen/build` and builds
`llc clang lld llvm-ar`, then smoke-tests the patches across Windows and Linux
fixtures:
- `lumen/tests/lumen_gc_triple.ll`
- `lumen/tests/lumen_systems_driver.ll`
- `lumen/tests/lumen_linux_x86_64.ll`
- `lumen/tests/lumen_linux_aarch64.ll`

`lumen/scripts/bundle.sh` packages a self-contained toolchain:
- **Windows:** patched clang + lld (`ld.lld`, `lld-link`) + `llvm-ar` + clang's
  resource dir + libgcc + mingw sysroot (`.zip`) for `%LOCALAPPDATA%/Lumen/llvm`.
- **Linux (`x86_64` / `aarch64`):** patched `clang`, `lld`/`ld.lld`, `llvm-ar`,
  and clang resource headers (`.tar.gz` + `.sha256`, relying on system glibc/CRT)
  for `${XDG_DATA_HOME:-$HOME/.local/share}/lumen/llvm`.

CI workflow [`.github/workflows/build-release.yml`](../.github/workflows/build-release.yml)
builds and self-tests both `x86_64` and `aarch64` Linux bundles on Ubuntu runners
and uploads them to GitHub Releases on `llvm-*-lumen` tags or manual dispatch.

`lumen/patches/` keeps the patches for record / regeneration; `lumen/docs/patches.md`
explains each. `lumen/LLVM_VERSION` records the upstream tag this branch is based
on (`llvmorg-21.1.6`).
