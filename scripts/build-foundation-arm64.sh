#!/bin/bash
# Rebuild only the arm64 slice of bin/lib/Foundation.dylib from sources (the full build
# cannot run here: its mingw cross compiler is missing). The x86_64 slice is kept.
set -e
cd /home/UKE/safaribringup/safari-quest/scion/src
T=/home/UKE/safaribringup/safari-quest/tmp/fnd-arm64
mkdir -p $T
G="-target arm64-apple-macos11 -O2 -fno-stack-protector"
W="-Wall -Wno-unused-parameter"
QUIET="-Wno-objc-protocol-method-implementation -Wno-nonnull -Wno-missing-noescape -Wno-unused-property-ivar \
  -Wno-objc-missing-super-calls -Wno-objc-designated-initializers -Wno-incomplete-implementation -Wno-objc-method-access \
  -Wno-atomic-property-with-user-defined-accessor -Wno-gnu-folding-constant -Wno-mismatched-parameter-types"
OBJC="-fobjc-runtime=macosx-11 -fno-objc-arc -fobjc-exceptions -funwind-tables -fconstant-cfstrings"
FOUNDATION="NSString collections system regex json runloop extra swift calendar url plist coder cf more kvo eventkit xpc constlit compat account"
for f in $FOUNDATION; do
  echo "  $f"
  clang $G -ffreestanding $W $QUIET -isystem ../sdk/include $OBJC -fexceptions -c foundation/$f.m -o $T/f_${f}_arm64.o
done
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /System/Library/Frameworks/Foundation.framework/Versions/A/Foundation \
  -o $T/fnd_arm64.dylib $T/f_*_arm64.o ../bin/lib/libobjc.A.dylib ../bin/lib/libSystem.B.dylib
[ -f /home/UKE/safaribringup/safari-quest/tmp/Foundation.dylib.orig ] || cp ../bin/lib/Foundation.dylib /home/UKE/safaribringup/safari-quest/tmp/Foundation.dylib.orig
llvm-lipo ../bin/lib/Foundation.dylib -thin x86_64 -output $T/fnd_x86_64.dylib
llvm-lipo -create $T/fnd_x86_64.dylib $T/fnd_arm64.dylib -output ../bin/lib/Foundation.dylib
llvm-lipo -info ../bin/lib/Foundation.dylib
echo "Foundation.dylib rebuilt (arm64 slice)"
