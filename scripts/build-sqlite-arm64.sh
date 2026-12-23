#!/bin/bash
# Build libsqlite3.dylib (arm64) for the Scion guest from the SQLite amalgamation.
# There is no pre-existing libsqlite3.dylib in the guest set, so nothing is overwritten
# until the final install step (guarded by INSTALL=1).
set -e
cd /home/UKE/safaribringup/safari-quest
SRC=tmp/sqlite/sqlite-amalgamation-3550000
T=tmp/sqlite-build
mkdir -p $T
DEFS="-DSQLITE_THREADSAFE=1 \
  -DSQLITE_OMIT_LOAD_EXTENSION \
  -DSQLITE_USE_URI=1 \
  -DSQLITE_WITHOUT_ZONEMALLOC \
  -DSQLITE_ENABLE_LOCKING_STYLE=0 \
  -DSQLITE_ENABLE_FTS3 -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS5 \
  -DSQLITE_ENABLE_COLUMN_METADATA"
clang -target arm64-apple-macos11 -O2 -fno-stack-protector $DEFS \
  -isysroot scion/sdk/darwin -isystem scion/sdk/include \
  -c $SRC/sqlite3.c -o $T/sqlite3_arm64.o
ld64.lld -dylib -arch arm64 -platform_version macos 11.0 11.0 \
  -install_name /usr/lib/libsqlite3.dylib \
  -o $T/libsqlite3.dylib $T/sqlite3_arm64.o scion/bin/lib/libSystem.B.dylib
llvm-nm --defined-only --extern-only $T/libsqlite3.dylib | grep -c ' _sqlite3_' || true
if [ "${INSTALL:-0}" = 1 ]; then
  cp $T/libsqlite3.dylib scion/bin/lib/libsqlite3.dylib
  echo "installed scion/bin/lib/libsqlite3.dylib"
fi
echo "OK $T/libsqlite3.dylib"
