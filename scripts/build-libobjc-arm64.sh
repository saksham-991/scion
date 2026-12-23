#!/bin/bash
# Rebuild only the arm64 slice of bin/lib/libobjc.A.dylib from sources (the full build cannot run here:
# its mingw cross compiler is missing). The x86_64 slice is kept.
set -e
cd /home/UKE/safaribringup/safari-quest/scion/src
T=/home/UKE/safaribringup/safari-quest/tmp/objc-arm64
mkdir -p $T
G="-target arm64-apple-macos11 -O2 -fno-stack-protector"
W="-Wall -Wno-unused-parameter"
O="$G -ffreestanding -funwind-tables -fexceptions $W -Wno-deprecated-non-prototype"
clang $O -std=c11 -c objc/objc.c -o $T/objc.o
clang $O -fobjc-runtime=macosx-11 -fno-objc-arc -fobjc-exceptions -Wno-objc-root-class -c objc/NSObject.m -o $T/nsobject.o
clang -target arm64-apple-macos11 -c objc/msgsend_arm64.s -o $T/msgsend.o
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /usr/lib/libobjc.A.dylib -o $T/objc_arm64.dylib \
  $T/objc.o $T/nsobject.o $T/msgsend.o ../bin/lib/libc++.1.dylib ../bin/lib/libSystem.B.dylib
[ -f /home/UKE/safaribringup/safari-quest/tmp/libobjc.A.dylib.orig ] || cp ../bin/lib/libobjc.A.dylib /home/UKE/safaribringup/safari-quest/tmp/libobjc.A.dylib.orig
llvm-lipo ../bin/lib/libobjc.A.dylib -thin x86_64 -output $T/objc_x86_64.dylib
llvm-lipo -create $T/objc_x86_64.dylib $T/objc_arm64.dylib -output ../bin/lib/libobjc.A.dylib
llvm-lipo -info ../bin/lib/libobjc.A.dylib
echo "libobjc.A.dylib rebuilt (arm64 slice)"
