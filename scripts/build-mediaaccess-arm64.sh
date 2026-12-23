#!/bin/bash
# Build the stub MediaAccessibility dylib (arm64) and install it where Scion's loader
# looks for /System/Library/Frameworks/MediaAccessibility.framework/MediaAccessibility:
# bin/lib/MediaAccessibility.dylib.
set -e
cd /home/UKE/safaribringup/safari-quest
T=$PWD/tmp/mediaaccess-stub
clang -target arm64-apple-macos11 -O2 -ffreestanding -fconstant-cfstrings -c "$T/MediaAccessibility.c" -o "$T/MediaAccessibility.o"
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /System/Library/Frameworks/MediaAccessibility.framework/MediaAccessibility \
  -o "$T/MediaAccessibility" "$T/MediaAccessibility.o" scion/bin/lib/Foundation.dylib scion/bin/lib/libSystem.B.dylib
llvm-lipo -info "$T/MediaAccessibility"
cp "$T/MediaAccessibility" scion/bin/lib/MediaAccessibility.dylib
echo "MediaAccessibility stub installed at scion/bin/lib/MediaAccessibility.dylib"
