#!/bin/bash
# Rebuild only the arm64 slice of bin/lib/Metal.dylib from sources (the full build
# cannot run here: its mingw cross compiler is missing). The x86_64 slice is kept.
set -e
cd /home/UKE/safaribringup/safari-quest/scion/src
T=/home/UKE/safaribringup/safari-quest/tmp/mtl-arm64
mkdir -p $T
G="-target arm64-apple-macos11 -O2 -fno-stack-protector"
W="-Wall -Wno-unused-parameter"
QUIET="-Wno-objc-protocol-method-implementation -Wno-nonnull -Wno-missing-noescape -Wno-unused-property-ivar \
  -Wno-objc-missing-super-calls -Wno-objc-designated-initializers -Wno-incomplete-implementation -Wno-objc-method-access \
  -Wno-atomic-property-with-user-defined-accessor -Wno-gnu-folding-constant -Wno-mismatched-parameter-types"
OBJC="-fobjc-runtime=macosx-11 -fno-objc-arc -fobjc-exceptions -funwind-tables -fconstant-cfstrings"
KIT="-isysroot ../sdk/darwin -isystem ../sdk/include $W $QUIET -Wno-objc-property-no-attribute -Wno-objc-protocol-property-synthesis -Wno-protocol"
for f in Metal MetalFX; do
  echo "  $f"
  clang $G $KIT -Wno-deprecated-declarations $OBJC -c metal/$f.m -o $T/mtl_${f}_arm64.o
done
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /System/Library/Frameworks/Metal.framework/Versions/A/Metal \
  -o $T/mtl_arm64.dylib $T/mtl_Metal_arm64.o $T/mtl_MetalFX_arm64.o \
  ../bin/lib/Foundation.dylib ../bin/lib/libobjc.A.dylib ../bin/lib/libSystem.B.dylib
[ -f /home/UKE/safaribringup/safari-quest/tmp/Metal.dylib.orig ] || cp ../bin/lib/Metal.dylib /home/UKE/safaribringup/safari-quest/tmp/Metal.dylib.orig
llvm-lipo ../bin/lib/Metal.dylib -thin x86_64 -output $T/mtl_x86_64.dylib
llvm-lipo -create $T/mtl_x86_64.dylib $T/mtl_arm64.dylib -output ../bin/lib/Metal.dylib
llvm-lipo -info ../bin/lib/Metal.dylib
echo "Metal.dylib rebuilt (arm64 slice)"
