#!/bin/bash
# Decode every import stub called from a WebKit function: stub -> GOT slot -> import name.
# Stub shape: adrp x17, page; add x17, x17, #imm; ldr x16, [x17]; braa x16, x17
# usage: decode-stubs.sh <func_start_hex> <func_end_hex>
M=/home/UKE/safaribringup/tmp/webkit.arm64e
G=/home/UKE/safaribringup/tmp/gotdecode.py
llvm-objdump -d --start-address=$1 --stop-address=$2 "$M" \
 | grep -oE 'bl\s+0x[0-9a-f]+' | awk '{print $2}' | sort -u | while read -r t; do
    tt=$((t))
    if [ "$tt" -lt $((0x102d8a0)) ] || [ "$tt" -gt $((0x10455a0)) ]; then continue; fi
    dis=$(llvm-objdump -d --start-address=$((tt-8)) --stop-address=$((tt+16)) "$M")
    adrp=$(echo "$dis" | grep -oE 'adrp\s+x[0-9]+, 0x[0-9a-f]+' | tail -1 | awk '{print $3}')
    add=$(echo "$dis" | grep -oE 'add\s+x[0-9]+, x[0-9]+, #0x[0-9a-f]+' | tail -1 | grep -oE '#0x[0-9a-f]+' | tr -d '#')
    ldr=$(echo "$dis" | grep -oE 'ldr\s+x[0-9]+, \[x[0-9]+, #0x[0-9a-f]+\]' | tail -1 | grep -oE '#0x[0-9a-f]+' | tr -d '#')
    [ -z "$adrp" ] && continue
    got=$((adrp + ${add:-${ldr:-0}}))
    name=$(python3 "$G" "$M" "$(printf '0x%x' $got)" 2>/dev/null)
    printf 'stub %s got %s -> %s\n' "$(printf '0x%x' $tt)" "$(printf '0x%x' $got)" "${name:-<decode failed>}"
done
