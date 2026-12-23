#!/bin/bash
# Rebuild only the arm64 slice of bin/lib/AppKit.dylib from sources (the full build
# cannot run here: its mingw cross compiler is missing). The x86_64 slice is kept.
set -e
cd /home/UKE/safaribringup/safari-quest/scion/src
T=/home/UKE/safaribringup/safari-quest/tmp/ak-arm64
mkdir -p $T
G="-target arm64-apple-macos11 -O2 -fno-stack-protector"
W="-Wall -Wno-unused-parameter"
QUIET="-Wno-objc-protocol-method-implementation -Wno-nonnull -Wno-missing-noescape -Wno-unused-property-ivar \
  -Wno-objc-missing-super-calls -Wno-objc-designated-initializers -Wno-incomplete-implementation -Wno-objc-method-access \
  -Wno-atomic-property-with-user-defined-accessor -Wno-gnu-folding-constant -Wno-mismatched-parameter-types"
OBJC="-fobjc-runtime=macosx-11 -fno-objc-arc -fobjc-exceptions -funwind-tables -fconstant-cfstrings"
KIT="-isysroot ../sdk/darwin -isystem ../sdk/include $W $QUIET -Wno-objc-property-no-attribute -Wno-objc-protocol-property-synthesis -Wno-protocol"
APPKIT="app window menu widgets cg cgdraw draw coretext layout nib document table misc statusbar lzfse assets notify iokit kits location"
for f in $APPKIT; do
  echo "  $f"
  clang $G $KIT -Wno-atomic-property-with-user-defined-accessor -Wno-objc-missing-super-calls -Wno-deprecated-declarations \
    $OBJC -c appkit/$f.m -o $T/ak_${f}_arm64.o
done
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /System/Library/Frameworks/AppKit.framework/Versions/C/AppKit \
  -o $T/ak_arm64.dylib $T/ak_*_arm64.o ../bin/lib/Metal.dylib ../bin/lib/Foundation.dylib ../bin/lib/libobjc.A.dylib ../bin/lib/libSystem.B.dylib
[ -f /home/UKE/safaribringup/safari-quest/tmp/AppKit.dylib.orig ] || cp ../bin/lib/AppKit.dylib /home/UKE/safaribringup/safari-quest/tmp/AppKit.dylib.orig
llvm-lipo ../bin/lib/AppKit.dylib -thin x86_64 -output $T/ak_x86_64.dylib
llvm-lipo -create $T/ak_x86_64.dylib $T/ak_arm64.dylib -output ../bin/lib/AppKit.dylib
llvm-lipo -info ../bin/lib/AppKit.dylib
echo "AppKit.dylib rebuilt (arm64 slice)"
