#!/bin/bash
# Build the stub TCC.framework/TCC dylib (arm64) and install it where Scion's
# loader looks for /System/Library/PrivateFrameworks/TCC.framework/TCC: bin/lib/TCC.dylib.
set -e
cd /home/UKE/safaribringup/safari-quest
T=$PWD/tmp/tcc-stub
OUT=$PWD/safari-18.6/System/Library/PrivateFrameworks/TCC.framework
mkdir -p "$OUT"
clang -target arm64-apple-macos11 -O2 -ffreestanding -fconstant-cfstrings -c "$T/TCC.c" -o "$T/TCC.o"
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /System/Library/PrivateFrameworks/TCC.framework/TCC \
  -o "$T/TCC" "$T/TCC.o" scion/bin/lib/Foundation.dylib scion/bin/lib/libSystem.B.dylib
llvm-lipo -info "$T/TCC"
cp "$T/TCC" "$OUT/TCC"
cp "$T/TCC" scion/bin/lib/TCC.dylib
echo "TCC.framework/TCC installed at $OUT/TCC and scion/bin/lib/TCC.dylib"
