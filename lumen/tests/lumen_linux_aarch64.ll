; Test Lumen-specific LLVM modifications on AArch64 GNU/Linux:
;  1. the "lumen" triple vendor  (aarch64-lumen-linux-gnu)
;  2. the gc "lumen" strategy     (registered, lowers cleanly)
;  3. fastcc i48 + AAPCS64 aggregate return + volatile MMIO
;   llc tests/lumen_linux_aarch64.ll -o -

target triple = "aarch64-lumen-linux-gnu"

declare void @lumen_collect()

define i64 @rooted(i64 %v) gc "lumen" {
entry:
  %slot = alloca i64
  store i64 %v, ptr %slot
  call void @lumen_collect()
  %r = load i64, ptr %slot
  ret i64 %r
}

define internal fastcc i48 @lmraw_acc(i48 %n, i48 %acc) gc "lumen" {
entry:
  %cmp = icmp sle i48 %n, 0
  br i1 %cmp, label %done, label %step

step:
  %n1 = sub i48 %n, 1
  %acc1 = add i48 %acc, %n
  %res = tail call fastcc i48 @lmraw_acc(i48 %n1, i48 %acc1)
  ret i48 %res

done:
  ret i48 %acc
}

define { i64, i64 } @aapcs64_pair(i64 %a, i64 %b) gc "lumen" {
entry:
  %p0 = insertvalue { i64, i64 } poison, i64 %a, 0
  %p1 = insertvalue { i64, i64 } %p0, i64 %b, 1
  ret { i64, i64 } %p1
}

define i64 @mmio_probe(ptr %mmio_reg) gc "lumen" {
entry:
  store volatile i32 305419896, ptr %mmio_reg, align 4
  %v = load volatile i32, ptr %mmio_reg, align 4
  call void @lumen_collect()
  %ext = sext i32 %v to i64
  ret i64 %ext
}
