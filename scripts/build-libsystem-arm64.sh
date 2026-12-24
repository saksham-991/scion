#!/bin/bash
# Rebuild only the arm64 slice of bin/lib/libSystem.B.dylib (the full build cannot run: no mingw
# cross compiler). Compiles the same objects as src/build.sh + build_rt.sh, links, checks that
# every symbol the old slice exported still exists, then swaps the slice into the universal file.
set -e
cd /home/UKE/safaribringup/safari-quest/scion/src
SDK=$PWD/../sdk/darwin
TP=$PWD/../deps/llvm-runtimes
U=$TP/libunwind/src
T=/home/UKE/safaribringup/safari-quest/tmp/ls-arm64
OUT=/home/UKE/safaribringup/safari-quest/out/rt/arm64/unwind
mkdir -p $T $OUT
G="-target arm64-apple-macos11 -O2 -fno-stack-protector"
W="-Wall -Wno-unused-parameter"
for f in libunwind.cpp UnwindLevel1.c UnwindLevel1-gcc-ext.c UnwindRegistersRestore.S UnwindRegistersSave.S; do
  case $f in *.cpp) X="-std=c++17 -fno-exceptions -fno-rtti -nostdinc++";; *.c) X="-std=c11";; *) X="";; esac
  taskset -c 0-2 nice -n 15 clang -target arm64-apple-macos11 -isysroot $SDK -O2 -fno-stack-protector -funwind-tables -DNDEBUG \
    -I$TP/libunwind/include $X -c $U/$f -o $OUT/${f%.*}.o
done
taskset -c 0-2 nice -n 15 clang $G -ffreestanding -std=c11 $W -Wno-deprecated-non-prototype -c libsystem.c -o $T/libsystem.o
taskset -c 0-2 nice -n 15 clang $G -ffreestanding -std=c11 $W -Wno-deprecated-non-prototype -c xpc.c -o $T/xpc.o
taskset -c 0-2 nice -n 15 clang $G -ffreestanding -std=c11 $W -Wno-deprecated-non-prototype -c dispatch.c -o $T/dispatch.o
taskset -c 0-2 nice -n 15 clang $G -ffreestanding -std=c11 $W -Wno-deprecated-non-prototype -c libc.c -o $T/libc.o
taskset -c 0-2 nice -n 15 clang $G -isysroot $SDK -std=c11 $W -c libc_ext.c -o $T/libc_ext.o
taskset -c 0-2 nice -n 15 clang $G -isysroot $SDK -std=c11 $W -Wno-deprecated-declarations -c stubs.c -o $T/stubs.o
taskset -c 0-2 nice -n 15 clang -target arm64-apple-macos11 -c swiftstubs.s -o $T/swiftstubs.o
taskset -c 0-2 nice -n 15 ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /usr/lib/libSystem.B.dylib -o $T/ls_arm64.dylib \
  $T/libsystem.o $T/xpc.o $T/dispatch.o $T/libc.o $T/libc_ext.o $T/stubs.o $T/swiftstubs.o $OUT/*.o
llvm-lipo ../bin/lib/libSystem.B.dylib -thin arm64 -output $T/old_arm64.dylib
REF=/home/UKE/safaribringup/safari-quest/tmp/libSystem.B.dylib.orig
[ -f $REF ] && llvm-lipo $REF -thin arm64 -output $T/ref_arm64.dylib || cp $T/old_arm64.dylib $T/ref_arm64.dylib
llvm-nm -g --defined-only $T/ref_arm64.dylib | awk 'NF>=3{print $3}' | sort -u > $T/old.syms
llvm-nm -g --defined-only $T/ls_arm64.dylib | awk 'NF>=3{print $3}' | sort -u > $T/new.syms
echo "old exports: $(wc -l < $T/old.syms), new exports: $(wc -l < $T/new.syms)"
if [ -n "$(comm -23 $T/old.syms $T/new.syms)" ]; then
  echo "ABORT: the new slice lacks symbols the old one had:"; comm -23 $T/old.syms $T/new.syms | head -20; exit 1
fi
echo "new symbols: $(comm -13 $T/old.syms $T/new.syms | tr '\n' ' ')"
[ -f /home/UKE/safaribringup/safari-quest/tmp/libSystem.B.dylib.orig ] || cp ../bin/lib/libSystem.B.dylib /home/UKE/safaribringup/safari-quest/tmp/libSystem.B.dylib.orig
llvm-lipo ../bin/lib/libSystem.B.dylib -thin x86_64 -output $T/ls_x86_64.dylib
llvm-lipo -create $T/ls_x86_64.dylib $T/ls_arm64.dylib -output ../bin/lib/libSystem.B.dylib
llvm-lipo -info ../bin/lib/libSystem.B.dylib
echo "libSystem.B.dylib rebuilt (arm64 slice)"
