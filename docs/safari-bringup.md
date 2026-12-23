# Safari-on-Scion bring-up log

Living document. Appended as work progresses.
Last updated: 2026-12-23 (run55 in flight).

Workspace: `/home/UKE/uke-work/safari-quest`
Goal: launch real Safari (arm64 macOS app tree, Safari 18.6) on this aarch64 Fedora
tablet via Scion - Metal -> Vulkan on Turnip, CPU executing ARM natively - and keep
fixing startup until it can browse.

## Hard rules

- Never use `/tmp`; work under `/home/UKE` (scripts use `tmp/` inside the workspace).
- No reboots, no kernel build/flash for this tablet, never restart/reload the primary
  Hyprland session.
- Pin all agent work to cpu0-2 (the three Cortex-A520 cores): `taskset -c 0-2`.
  Zero agent code on A720 (3-6) or X4 (7).
- RAM below 6.2 GiB; never suspend/hibernate.
- Agent GUI activity never on the physical desktop; the isolated headless Hyprland
  desktop (VNC 127.0.0.1:5900) is for GPU work only.
- Downloads via `aria2c -x16`. Screenshots go to `~/Downloads`.
- Serialize disk work, idle I/O priority (`ionice -c 3`), low parallelism: the UFS
  controller throws fatal OCS errors under heavy I/O (see INCIDENT below).
- Do not modify Apple's app binaries; engineer around them in Scion's own sources.

## Where things live

- Scion tree: `/home/UKE/uke-work/safari-quest/scion` (uncommitted changes; nothing
  committed or pushed).
- Safari 18.6 tree: `/home/UKE/uke-work/safari-quest/safari-18.6`
  (main bundle root; `System/Applications/Safari.app`, `System/Library/...`).
- Guest libs: `scion/bin/lib/*.dylib` (symlinks into the Safari/Scion trees;
  Safari stack uses `StagedFrameworks`).
- Thin slices for disassembly: `tmp/Safari.arm64`, `tmp/SafariCore.arm64`,
  `tmp/JSC.arm64`, `tmp/SafariShared.arm64`.
- Run logs: `safari-runN.log` in the workspace (run4-6 and run25 are missing).
- Helper: `tmp/chained.py` (GOT slot -> import name resolver),
  `tmp/build-foundation-arm64.sh`, `tmp/build-libsystem-arm64.sh` (surgical rebuilds:
  arm64 slice only, x86_64 slice preserved).
- Agent desktop helpers: `~/.local/bin/agent-{start,stop,run,shot,input,status}`.

## Reproduce a run

```sh
cd /home/UKE/uke-work/safari-quest
SDL_VIDEODRIVER=dummy SCION_CRASH_REGS=1 SCION_EXIT_DUMP=1 \
  timeout 240 taskset -c 0-2 nice -n 15 ionice -c 3 \
  ./scion/bin/scion "./safari-18.6/System/Applications/Safari.app" > safari-runN.log 2>&1
echo "safari exit=$?"
grep -E 'Terminating|signal|exit hostcall' safari-runN.log | head -4
```

Useful env switches:
- `SCION_CRASH_REGS=1` - guest registers + x29 frame chain on crash.
- `SCION_EXIT_DUMP=1` - dump on exit hostcall.
- `SCION_TRACE=1` - image bases, bind logs (`resolve ...` lines).
- `SCION_TRACE_MSG=1` - trace ObjC sends.
- `SCION_BUNDLE_LOG=1` - `SCION_BUNDLE: url=... scheme=... path=... -> ... caller=...`
  from NSBundle `bundleWithURL:` in `plist.m`.

Rebuild helpers:

```sh
# Foundation / libSystem (fast, surgical; keeps x86_64 slice):
taskset -c 0-2 nice -n 15 ionice -c 3 bash tmp/build-foundation-arm64.sh
taskset -c 0-2 nice -n 15 ionice -c 3 bash tmp/build-libsystem-arm64.sh
# Scion host binary:
cd scion && export TMPDIR=/home/UKE/uke-work/safari-quest/tmp && \
  taskset -c 0-2 nice -n 15 ionice -c 3 env HOST_ONLY=1 src/build.sh
```

GUI runs must use `SDL_VIDEODRIVER=x11` (the user session sets
`wayland,x11,windows`, which overrides Scion's X11 hint; WINDOW FIX V2).

## Environment facts (verified)

- Host: Fedora aarch64, kernel 7.3.1-107, Snapdragon tablet (X4 + 3x A720 + 3x A520),
  Turnip Adreno 735, Vulkan 1.4.363, Mesa 26.3.2.
- This CPU has FEAT_FPAC: real AUTIA on unsigned pointers raises SIGILL, so PAC stays
  fully emulated in Scion (never execute real auth).
- Scion 0.5.2 aarch64 AppImage extracted at `squashfs-root/` (30 guest dylibs).
- Scion runs darwin-arm64 Mach-O natively (esbuild --version exits 0).
- Metal triangle renders correctly on Turnip; MTKView window renders 220 frames.
- VK_EXT_external_memory_host missing on Turnip -> Metal buffers copy instead of
  zero-copy (performance only).
- Full Scion build is impossible here (`x86_64-w64-mingw32-g++-posix`, `ld64.lld-18`,
  `llvm-lipo-18` missing); the surgical scripts use `ld64.lld` / `llvm-lipo`.

## Reading a crash (conventions that matter)

- Image bases are deterministic in this session:
  Safari 0x101060000, libSystem 0x100100000, Foundation 0x100210000, libobjc 0x100330000,
  SafariCore 0x1025e0000, SafariSharedUI 0x10dab0000, thunk page 0x10df80000.
  offset = pc - base.
- Exit dump: `pc=10df80084` is the exit thunk; shell status = x0 & 0xff.
- `addr=d65f03c0d4000201` is the *contents* of the exit thunk
  (`svc #16; ret`) read as data through a GOT slot bound to the missing stub -
  it exists in no file. Any deref of that value means "a data import was bound
  to code".
- Thin-slice objdump annotations/symbolication can be wrong (nlist out of sync);
  trust addresses + chained fixups, not labels.
- `llvm-nm --arch=arm64` on a fat file can silently miss; thin the slice first
  (`llvm-lipo ... -thin arm64`).
- `llvm-strings` ignores `--arch` (reads the first slice only) - thin first.
- `llvm-objdump` on a 20 MB slice is slow; use
  `--start-address=0x... --stop-address=0x...`.

Resolving a GOT slot:

```sh
python3 tmp/chained.py tmp/Safari.arm64 at 0xabb2e8 1
# 0xabb2e8 in __objc_classrefs
#   0xabb2e8: BIND auth=0 ord=1073 _OBJC_CLASS_$_NSDictionary add=0 key=None
```

Then find the load in the disassembly (adrp base + ldr offset = slot) and decide:
code import, ObjC class, CF function, or data constant.

## Import-resolution policy in Scion (`scion/src/dyld.cpp`, `resolve()`)

- Search the ordinal's target image first, then every loaded image.
- Weak import not provided -> NULL, like dyld.
- `_os_signpost_enabled` -> return-0 thunk.
- Missing `_CF*` / `__CF*` functions -> return-0 thunk (`g_return0_stub`).
- `_kCF*` / `__kCF*` data constants -> NULL (never a code thunk: a thunk in a data
  slot is dereferenced as data and yields thunk bytes).
- `_OBJC_CLASS_$_` / `_OBJC_METACLASS_$_` -> NULL + recorded in `g_missing_weak`
  (the ObjC runtime skips NULL classrefs; a code stub here would be read as a Class).
- Everything else -> recorded in `g_missing` and bound to `g_missing_stub`
  (the loud exit thunk).

KNOWN POLICY GAP: `___kCFBooleanFalse` (Mach-O triple underscore = C
`__kCFBooleanFalse`) does not match `_kCF` or `__kCF` and would get the code stub.
Foundation currently exports it, so it resolves, but the policy should strip all
leading underscores and then check for `kCF`. Fix pending the next scion rebuild.

## THE big lesson: Mach-O underscore counts

A C identifier `foo` becomes Mach-O symbol `_foo` (one extra underscore).
So an import named `__CFBundleCopyBundleURLForExecutableURL` means the C name is
`_CFBundleCopyBundleURLForExecutableURL` (ONE leading underscore).

We had defined the C functions as `__CFBundleCopy...` -> exported
`___CFBundleCopy...` -> the import never matched, silently bound to the stub.
Rename to `_CFBundleCopy...` fixed it. Always compare the EXACT Mach-O strings
(`chained.py` import vs `llvm-nm` definition), never the source names.

## Cumulative verified fixes

- PAC instruction emulation in `scion/src/arm64.cpp` (`pauth()`): RETAA/RETAB,
  BRAA/BLRAA family, LDRAA/LDRAB, PACGA -> 0. Verified against ARM ARM/QEMU/LLVM.
- Chained fixup pointer formats 12 (ARM64E_USERLAND24) supported by the reader.
- NSRangeException in `safari_safariLibraryDirectory`: NSSearchPath user fallback
  for unknown mask bits (0x10000 is a private Foundation shared-user domain bit;
  fall back only when mask has bits outside `NSAllDomainsMask` and array empty).
- `_CKErrorDomain` + rest of CK constants (CKErrorDomain, CKContainerIDKey,
  CKCurrentUserDefaultName, CKErrorRetryAfterKey, CKErrorUserDidResetEncryptedDataKey,
  CKPartialErrorsByItemIDKey, CKRequestUUID, CKUnderlyingFunctionErrorKey,
  CKAccountChangedNotification, `stringForCKErrorCode(long)`) exported from
  Foundation `cf.m`.
- `_kCFBundleShortVersionStringKey` / `_kCFBundleDisplayNameKey` provided;
  dyld `_kCF` NULL policy added.
- `-[NSDictionary keysSortedByValueUsingSelector:]` implemented.
- `SecItemCopyMatching/Add/Update/Delete` in libSystem returning errSecItemNotFound
  (-25300).
- `os_variant_*` (false), `__sl_dlopen/__sl_dlsym/__sl_dlerror` (NULL) in libSystem.
- `NSProcessInfo beginActivityWithOptions:reason:`, `endActivity:`,
  `performActivityWithOptions:reason:usingBlock:`,
  `performExpiringActivityWithReason:usingBlock:`.
- Constants added to `cf.m`: `_ACAccountStoreDidChangeNotification`,
  `_APP_SANDBOX_READ_WRITE`, `_CONTAINER_PERSONA_PRIMARY`, kSec query constants,
  `kLXLexiconLocaleKey`, `_kTCCService*`, `_SWCServiceTypeWebCredentials`.
- `+[NSLocale internetServicesRegion]` -> countryCode or "US".
- `+[NSUserDefaults _web_preferredLanguageCode]` -> first preferred language or "en".
- `+[NSURL _lp_URLWithUserTypedString:relativeToURL:]` -> scheme-aware heuristic
  (https for host-like input).
- `NSBundle initWithPath:` accepts executables inside bundles: realpath resolves
  symlinks, walks up to `*.framework/*.app/*.bundle` or dir with Info.plist,
  translates Darwin `/System/...` paths via main-bundle root, loaded-image basename
  fallback for StagedFrameworks.
- `_CFBundleCopyBundleURLForExecutableURL` / `_CFBundleCopyFrameworkURLForExecutablePath`
  (correct single-underscore C names) in `cf.m`.
- TextInputSources data constants in `cf.m`:
  `kTISCategoryKeyboardInputSource`, `kTISPropertyInputSourceCategory`,
  `kTISPropertyInputSourceIsInvisible`, `kTISPropertyIntendedLanguage`,
  `kTISPropertyInputSourceLanguages` (NSString values).
- `__stack_chk_guard` exists in libSystem (`src/libsystem.c`).
- All opencode/opencode-pty processes and threads pinned to cpu0-2
  (verified `Cpus_allowed_list: 0-2`); `pin-watch.sh` re-pins by ancestry every 60 s.

## Run log

Chronological. Early entries are summarized from the checkpoint; recent ones detailed.

| run | outcome |
|-----|---------|
| 1-2 | SIGSEGV pc=100332c28 addr=d65f03c0d4000289 (bad IMP/function pointer in libobjc+0x2c28). |
| 3 | (no matching line) |
| 7 | exit hostcall x0=203 lr=1040b4134 |
| 8-9 | exit hostcall x0=100000000 lr=1040b3750 |
| 10 | exit hostcall x0=1058287b8 lr=10402843c |
| 11 | exit hostcall x0=10599d964 lr=1056fefd0 |
| 12 | exit hostcall x0=0 lr=1056eeee0 |
| 13 | exit hostcall x0=11034e5f8 lr=1056fbcfc |
| 14 | exit hostcall x0=11034e7b8 lr=1056cf0a8 |
| 15 | exit hostcall x0=0 lr=1040062d4 |
| 16 | (no matching line) |
| 17 | exit hostcall x0=0 lr=104041f94 |
| 18 | exit hostcall x0=10e86d690 lr=104059154 |
| 19 | exit hostcall x0=10e86d690 lr=1040591d4 |
| 20 | exit hostcall x0=0 lr=104067f90 |
| 21 | exit hostcall x0=1002ba710 lr=104067f0c |
| 22 | exit hostcall x0=1061f1e0b lr=1060357a4 |
| 23 | NSRangeException: -[NSArray objectAtIndex:]: index 0 beyond bounds [0 .. -1] -> fixed (safari_safariLibraryDirectory search-path fallback). |
| 24 | SIGSEGV pc=102625f20 addr=0. |
| 26-28 | SIGSEGV pc=100337e0c addr=d65f03c0d4000201 (thunk bytes as data). |
| 29 | NSInvalidArgumentException: -[NSMutableDictionary keysSortedByValueUsingSelector:] -> implemented. |
| 30 | SIGSEGV pc=100337e0c addr=d65f03c0d4000201. |
| 31 | exit hostcall x0=10e999b10 lr=102619a1c. |
| 32 | NSInvalidArgumentException: -[NSProcessInfo beginActivityWithOptions:reason:] -> implemented. |
| 33 | exit hostcall x0=102708bc0 lr=10260f518. |
| 34 | SIGSEGV pc=100337e0c addr=d65f03c0d4000201. |
| 35 | NSDictionary initWithObjects:forKeys:count: nil object from objects[2]. |
| 36 | SIGSEGV pc=100337e0c addr=d65f03c0d4000201. |
| 37 | exit hostcall x0=31c6efe60 lr=101374870. |
| 38-48 | same nil-object dictionary exception (repeated while fixing CK/kCF constants, MBP paths, etc.). |
| 49 | same nil-object exception; key=0x10dc42ee0 object=0x0. SCION_BUNDLE caller=0x10261ab2c = SafariCore+0x3ab2c (return from bundleWithURL:). |
| 50 | Same exception; SCION_TRACE showed `resolve __CFBundleCopy... -> missing` (underscore-count bug). |
| 51 | Rename fixed: `resolve ... -> 10021ade8 / 10021b0d0 from Foundation`; bundle URL file:///.../SafariSharedUI.framework/Versions/A/ -> ok. Next failure: +[NSLocale internetServicesRegion] unrecognized selector. |
| 52 | +[NSURL _lp_URLWithUserTypedString:relativeToURL:] unrecognized selector. |
| 53 | +[NSUserDefaults _web_preferredLanguageCode] unrecognized selector. |
| 54 | SIGSEGV pc=100337e0c addr=d65f03c0d4000201. regs: x0=x8=d65f03c0d4000201, x16=100337e08. frames: 100223dbc (Foundation) <- 101374df8 (Safari 0x314df8) <- 101374cc0 (0x314cc0) <- 10db23e68 (SafariSharedUI) <- ... |
| 55 | TIS crash gone. exit hostcall x0=10e9fabd0 lr=101374e0c (Safari 0x314e0c): a missing FUNCTION was called at 0x314e08. |
| 56 | SIGSEGV pc=101545520 addr=0: null deref in -[SearchProvidersController _setSystemDefaultProvider:] at 0x4e5520 (`ldr x8,[got 0xa11bb8]; ldr x3,[x8]` with x8=0 - _kCFWebServicesProviderDefaultDisplayNameKey bound NULL by policy). |
| 57 | exit hostcall x0=10012c088 lr=10260e988 (SafariCore 0x2e988): missing function called from -[WBSDiagnosticStateCollector registerWithSysdiagnose] at 0x2e984 -> stub 0x1071c0 -> slot 0x1b4150 = _os_state_add_handler. |
| 58-62 | Looked clean (exit=0) but was the loud exit thunk CALLED with x0=0: `bl` at Safari `0x48ce40` -> stub `0x6a1af0` -> slot `0xb2a2c0` = `_CRCopyCrashHistory` (private CrashReporter). Fixed by returning NULL from libSystem. |
| 63 | Real app code: NSInvalidArgumentException +[NSURLRequest setDefaultTimeoutInterval:] -> added class default timeout (more.m). |
| 64 | exit hostcall x0=0 lr=1067002b4 = WebCore+0x2802b4: `bl` at 0x2802b0 -> stub 0x3174a10 -> slot 0x365a488 = _TECGetWebTextEncodings. |
| 66 | Same autorelease-pool exception: HOST_ONLY builds only bin/scion, never guest dylibs (AppKit.dylib was still from Dec 22). |
| 67 | AppKit.dylib surgically rebuilt (arm64 slice): SIGSEGV pc=100110608 addr=0x10 (no regs saved in that run). |
| 68 | Same SIGSEGV with regs: pc=_dispatch_sync_f+0x18 (`ldr w8,[x0,#0x10]`), x0=queue=NULL, x2=_call_block. Something calls dispatch_barrier_sync(NULL, block); fp chain unreliable (nearest SafariCore lr in safari_filenameByFixingIllegalCharacters, which does not call it). |
| 69 | NULL-queue diagnostic: `SCION_DISPATCH: NULL queue in dispatch_sync_f from 0x102604258 fn=0x10011092c`; still SIGSEGV. |
| 70 | NULL queue now runs the block inline (concurrent-queue semantics): no crash there; next exit via a missing import, lr=1026997b8. First misattributed to `_objc_retainAutoreleasedReturnValue` by assuming SafariCore base 0x1025e0000. |
| 71 | SCION_TRACE rerun. Exit regs: x17=102784308, x0 = C string "file:/home/UKE/L..." (a sqlite path, not an object). SafariCore is at 0x1025d0000 in this run, so lr=SafariCore+0xc97b8 = `-[WBSSQLiteDatabase _openWithFlags:useLock:vfs:error:]`; its `bl 0x107530` stub loads __auth_got 0x1b4308 = `_sqlite3_open_v2`, which is missing (no libsqlite3.dylib anywhere in the guest set). Base addresses are NOT deterministic across runs - always read them from the trace. |

Missing runs (4-6, 25) were superseded or lost; 25 was the SCION_TRACE run whose
trace lines are quoted as `safari-trace25.log`.

## run54 analysis (current thread)

Crash: SIGSEGV in libobjc `_objc_msgSend`, x0 = `d65f03c0d4000201` (exit-thunk bytes),
fault addr the same. Frame chain pointed at Safari `0x314df8`, i.e. the return from
`bl _objc_msgSend$dictionaryWithObjects:forKeys:count:` at `0x314df4` inside
`installedInputMethods` (`0x314d54`). Foundation's dictionary init is the inner frame.

Disassembly (`llvm-objdump -d --start-address=0x314d54 --stop-address=0x315090`):

```
314dac: adrp x8, 0xa11000
314db0: ldr  x8, [x8, #0xe38]   ; slot 0xa11e38
314db4: ldr  x8, [x8]           ; double deref: slot -> &var -> value
...
314dc4: adrp x10, 0xa11000
314dc8: ldr  x10, [x10, #0xe40] ; slot 0xa11e40
314dd0: stp  x8, x10, [x29, #-0x80]   ; objects[]
314dd4: adrp x8, 0xa11000
314dd8: ldr  x8, [x8, #0x978]   ; slot 0xa11978 (single deref)
314ddc: stp  x9, x8, [x29, #-0x70]    ; keys[]
314de0: adrp x8, 0xabb000
314de4: ldr  x0, [x8, #0x2e8]   ; classref 0xabb2e8
314df0: mov  w4, #2
314df4: bl   _objc_msgSend$dictionaryWithObjects:forKeys:count:
```

Resolved slots:

```
0xa11e28: BIND ord=965  _kTISCategoryKeyboardInputSource
0xa11e38: BIND ord=967  _kTISPropertyInputSourceCategory
0xa11e40: BIND ord=968  _kTISPropertyInputSourceIsInvisible
0xa11e48: BIND ord=969  _kTISPropertyInputSourceLanguages
0xa11e50: BIND ord=970  _kTISPropertyIntendedLanguage
0xa11978: BIND ord=815  ___kCFBooleanFalse         (exported by Foundation)
0xa11988: BIND ord=817  ___stack_chk_guard         (exported by libSystem)
0xb52888: __bss, raw 0 (once/cache variable)
0xabb2e8: BIND ord=1073 _OBJC_CLASS_$_NSDictionary  (exported by Foundation)
```

Root cause: the five `_kTIS...` data constants were not provided anywhere, so their
GOT slots were bound to `g_missing_stub`. The code double-derefs those slots, so the
dictionary received the thunk's instruction bytes as keys/objects; Foundation's
dictionary init then sent an ObjC message to them and crashed reading the "isa".
This is the same failure class as the earlier `d65f03c0d4000201` crashes: a data
import bound to code.

Fix: five TIS constants added to `scion/src/foundation/cf.m` as NSString values.
Rebuild Foundation + run55 launched.

## run55 analysis

TIS constants fix landed: the dictionary crash is gone. New failure is a clean
"missing function called":

```
safari exit=208 (x0 & 0xff of 0x10e9fabd0)
scion: exit hostcall x0=10e9fabd0 pc=10df80084 lr=101374e0c
```

lr = Safari `0x314e0c`, i.e. return from `bl 0x6a27c0` at `0x314e08` in
`installedInputMethods`. Stub resolution:

```
0x6a27c0: adrp x17, 0xb2a000; add x17, x17, #0x928; ldr x16, [x17]; braa x16, x17
0xb2a928: BIND auth=1 ord=2135 _TISCreateInputSourceList
0x6a27d0 (next stub, used at 0x314ea4 / 0x314edc):
0xb2a930: BIND auth=1 ord=2136 _TISGetInputSourceProperty
```

AG2 verified independently: those two are the only TIS imports in this function;
the other stubs are objc_retain/release/retainAutoreleasedReturnValue/
enumerationMutation, __Unwind_Resume and __stack_chk_fail.

Fix: in `cf.m`:

```c
CFArrayRef TISCreateInputSourceList(CFDictionaryRef properties, Boolean includeAllInstalled) { return (CFArrayRef)@[]; }
CFTypeRef TISGetInputSourceProperty(CFTypeRef source, CFStringRef propertyKey) { return NULL; }
```

No input methods exist on this system, so an empty list is the honest answer.
Rebuild + run56 launched.

## run56 analysis

SIGSEGV pc=101545520 addr=0, inside `-[SearchProvidersController _setSystemDefaultProvider:]`
(start 0x4e54c8). Faulting sequence:

```
4e5518: adrp x8, 0xa11000
4e551c: ldr  x8, [x8, #0xbb8]   ; slot 0xa11bb8
4e5520: ldr  x3, [x8]           ; x8 == 0 -> null deref
```

Slot resolution:

```
0xa11bb8: BIND ord=887 _kCFWebServicesProviderDefaultDisplayNameKey
0xa11bc0: BIND ord=888 _kCFWebServicesProviderIdentifierKey
```

Root cause: the `_kCF` policy binds these NULL (correct as a safety net - a
code thunk in a data slot is worse), but this call site derefs the slot as
`&global` (`ldr x8,[got]; ldr x3,[x8]`), so NULL is equally fatal.

Fix: provide both in `cf.m` as real CFString globals:

```c
const void *kCFWebServicesProviderDefaultDisplayNameKey = @"WebServicesProviderDefaultDisplayName";
const void *kCFWebServicesProviderIdentifierKey = @"WebServicesProviderIdentifier";
```

Lesson: when a `_kCF` NULL bind turns into a null deref, provide the constant;
do not weaken the policy.

## run57 analysis

exit hostcall x0=10012c088 lr=10260e988 (SafariCore 0x2e988), from
`-[WBSDiagnosticStateCollector registerWithSysdiagnose]`: `bl 0x1071c0` -> stub slot
`0x1b4150` = `_os_state_add_handler`. Fixed in `libsystem.c`:

```c
uint64_t os_state_add_handler(void *a, void *b) { return 0; }
uint64_t os_state_remove_handler(uint64_t h) { return 0; }
```

## run58-63 analysis (exit(0) disguise, then NSURLRequest)

run58 looked clean (`safari exit=0`) but was actually the loud exit thunk CALLED
with x0=0: `bl` at Safari `0x48ce40` -> stub `0x6a1af0` -> slot `0xb2a2c0`
`_CRCopyCrashHistory` (private CrashReporter; 7320 imports are missing in total,
so the trace's unimplemented list alone does not identify the called one - the lr
does). Fixed with `void *CRCopyCrashHistory(void) { return 0; }` in libsystem.c.

CORRECTION: an earlier version of this section blamed `_CGRectIsNull`; that came
from a wrong address computation (0x48CE40 + 0x214CB0 = 0x6A1AF0, not 0x6918F0).
The two CG geometry functions added to Foundation below are correct and harmless,
but were never the blocker. Lesson: decode the raw instruction and double-check
the sum.

run63 then reached real app code and threw
`+[NSURLRequest setDefaultTimeoutInterval:]: unrecognized selector`
(fixed in more.m with a static default timeout used by initWithURL:).

The CG fallbacks added meanwhile (always-loaded Foundation):

```c
bool CGRectIsNull(CGRect r) { return r.origin.x == __builtin_inf() || r.origin.y == __builtin_inf(); }
bool CGRectMakeWithDictionaryRepresentation(CFDictionaryRef d, CGRect *r) {
    NSDictionary *dict = (NSDictionary *)d;
    NSNumber *x = [dict objectForKey:@"X"], *y = [dict objectForKey:@"Y"];
    NSNumber *w = [dict objectForKey:@"Width"], *h = [dict objectForKey:@"Height"];
    if (!x || !y || !w || !h) return false;
    r->origin.x = [x doubleValue]; r->origin.y = [y doubleValue];
    r->size.width = [w doubleValue]; r->size.height = [h doubleValue];
    return true;
}
```

Build-error detours:
- `isinf` undeclared -> do NOT `#include <math.h>`: glibc's mathcalls.h conflicts
  with the Darwin SDK headers (9 errors). Use `__builtin_inf()`.

## Proactive _kCF audit (`tmp/audit_kcf.py`)

Byte-level adrp/ldr scan of Safari.arm64 __text against all `_kCF*` binds:
33 distinct `_kCF` symbols are referenced, 16 were not exported by Foundation -
each a future null-deref crash (the `ldr x8,[got]; ldr x?, [x8]` pattern).
Provided now in cf.m (values standard where known):

```
kCFBundleDisplayNameKey             CFBundleDisplayName
kCFBundleIconFileKey                CFBundleIconFile
kCFBundlePackageTypeKey             CFBundlePackageType
kCFBundleShortVersionStringKey      CFBundleShortVersionString
kCFBundleSupportedPlatformsKey      CFBundleSupportedPlatforms
kCFBundleURLSchemesKey              CFBundleURLSchemes
kCFBundleURLTypesKey                CFBundleURLTypes
kCFErrorDomainCFNetwork             kCFErrorDomainCFNetwork
kCFStreamErrorCodeKey               kCFStreamErrorCodeKey
kCFUserNotificationAlertHeaderKey   AlertHeader
kCFUserNotificationAlertMessageKey  AlertMessage
kCFUserNotificationAlternateButtonTitleKey  AlternateButtonTitle
kCFUserNotificationDefaultButtonTitleKey    DefaultButtonTitle
kCFUserNotificationIconURLKey       IconURL
kCFUserNotificationOtherButtonTitleKey      OtherButtonTitle
kCFAbsoluteTimeIntervalSince1970    978307200.0  (double! site does `ldr d0,[x8]`)
```

## System / pinning notes

- pin-watch.sh PPid parsing fixed (`awk '{ sub(/.*\) /, ""); print $2 }'`), daemon
  restarted; audit at that moment: 84 agent threads, all `Cpus_allowed_list: 0-2`.
  Remaining limits: a child that daemonizes/reparents escapes ancestry matching;
  subagent MODEL compute runs remotely and cannot be pinned - only local shell work.
- agent-run used `taskset -c 0-4` and agent-start launched Hyprland/wayvnc with
  `-c 0-4` (A720 cores 3-4!). Both scripts fixed to 0-2. The running agent-desktop
  instance could not be repinned in place (no live Hyprland/wayvnc found with the
  private runtime env - the instance looks stale; next agent-start uses 0-2).
- ChatGPT desktop (Electron 159.0.8154.113): blurry because it runs under XWayland
  (`xwayland: 1`) on a 3200x2136 panel with fractional scale 2.6666667 - XWayland
  gets an integer scale and Hyprland upscales the rest. User override
  `~/.local/share/applications/chatgpt.desktop` now launches
  `chatgpt --ozone-platform=wayland --enable-features=WaylandWindowDecorations`.
  Electron single-instance lock means the old process must fully quit first.
  Caveat from the binary's own strings: `--ozone-platform=wayland` is not
  compatible with Vulkan; if GPU accel degrades, fall back to XWayland with
  `--force-device-scale-factor=2.6666667`.
- AF4 audit: `__stack_chk_fail` exports as `___stack_chk_fail`; libswiftFoundation's
  x86_64 slice imports `_stack_chk_fail` (arm64 guest never runs it - add alias at a
  future libSystem rebuild if ever needed).

## run64-66 analysis (TEC, then AppKit private selector)

run64: exit(0) disguise again, lr=1067002b4 = WebCore+0x2802b4 (image identified by
segment extents, not by guess): `bl` at 0x2802b0 -> stub 0x3174a10 -> slot
`0x365a488` = `_TECGetWebTextEncodings`. Fixed in libsystem.c:

```c
int TECGetWebTextEncodings(unsigned selector, uint32_t *out) { if (out) *out = 0; return 0; }
```

run65: `NSInvalidArgumentException: -[BrowserApplication
_installAutoreleasePoolsOnCurrentThreadIfNecessary]: unrecognized selector`
(private NSApplication method). Added a no-op to `NSApplication` in
`src/appkit/app.m` (requires a full HOST_ONLY scion rebuild, not just Foundation).

## ChatGPT launcher (user request)

- `~/.local/share/applications/chatgpt.desktop` (user override; system entry
  untouched): `Exec=chatgpt --ozone-platform=wayland --enable-features=WaylandWindowDecorations %U`.
- `~/.local/bin/chatgpt` wrapper (first in PATH):
  `exec /usr/bin/chatgpt --ozone-platform=wayland "$@"` - every invocation gets it.
- Why blurry: XWayland (`xwayland: 1`) on a 3200x2136 panel with fractional scale
  2.6666667; XWayland clients get an integer scale and Hyprland upscales the rest.
- Electron single-instance lock: the old process must fully quit before new flags
  apply. Electron 159.0.8154.113. Caveat: the binary warns that ozone Wayland is
  incompatible with Vulkan; if GPU accel degrades, fall back to XWayland with
  `--force-device-scale-factor=2.6666667`.

## Verification verdicts (relayed subagents)

- AI1 (TEC out-param): `sp+0x14` is a 32-bit `TextEncoding`, not a CFArrayRef; the
  caller consumes only `ldr w8`. A 32-bit 0 write is safe and correct.
- AI2 (autorelease no-op): the selector has exactly one call site, in
  `-[AppController init]` at `0x28bec`; the return value is unused and no
  `objc_autoreleasePoolPush/Pop` pairing depends on it. No-op is safe.

## run67-70 analysis (dispatch NULL queue)

After the AppKit slice rebuild, Safari SIGSEGVs in `_dispatch_sync_f` with a NULL
queue (`x0=0`, fault at `[x0+0x10]`). A diagnostic in dispatch_sync_f printed:

```
SCION_DISPATCH: NULL queue in dispatch_sync_f from 0x102604258 fn=0x10011092c
```

The fp chain and the reported caller disagree with the raw instructions
(0x24250 in SafariCore calls `_objc_release`, not dispatch), so the frame chain is
unreliable here. `dispatch_queue_create` never returns NULL and
`dispatch_get_global_queue` always returns a valid queue, so the NULL is handed in
from app code (possibly a queue ivar that stayed nil after an earlier failed
lookup).

Decision: treat a NULL queue as "run the block synchronously inline" (like a
concurrent queue; cannot deadlock) and keep the diagnostic. This lets the run
continue and shows whether the NULL was benign or what breaks next.

## Open threads / next moves

1. run55 result (TIS constants). If the next failure is another missing TIS
   function (TISCreateInputSourceList etc.), implement it to return an empty list.
2. Generalize the `_kCF` policy in `dyld.cpp` (strip leading underscores, then
   check `kCF`) at the next scion rebuild.
3. `__bss` slot 0xb52888 - confirm it is a once-token/cache and not a missing data
   import (raw 0 = plain bss, not a bind, so likely fine).
4. Fix `pin-watch.sh` `/proc/<pid>/stat` PPid parsing (`awk '{print $4}'` breaks when
   comm contains spaces); consider `taskset -apc 0-2 <pid>`.
5. When `_SafariMain` reaches the event loop, revisit `CFRunLoopRunSpecific`
   (currently sleeps <=50 ms and returns timedOut) so events are actually processed.
6. No Safari window yet, so no Safari screenshot possible. Real PAC auth can never
   execute (FEAT_FPAC).

## Subagent/verification policy

The user's standing word: do not force subagents, but do use 5-10 relayed
verification subagents when there is a genuine need (exact symbol spellings,
blind-spot audits). Current in flight: A (loader dep mapping for libsqlite3 -
done: bin/lib basename lookup is sufficient, exact filename libsqlite3.dylib),
B (arm64 sqlite build recipe), C (VFS syscall coverage in Scion's libSystem).

## Incidents

- 2026-12-22 23:35: UFS controller (ufshcd-qcom) OCS fatal errors under heavy I/O;
  machine wedged, user forced reboot. Also Adreno HFI firmware timeout at 23:16
  under GPU load. Mitigation: serialize disk work, ionice idle, low parallelism,
  no GPU stress outside the isolated agent session.

## Guest filesystem note (2026-12-23)

Scion does not virtualize file paths: the guest sees the host HOME. Safari's
SQLite open in run71 used a path starting `file:/home/UKE/L...`, i.e. the real
`/home/UKE/Library` (Cookies/, Preferences/, Safari/ already created by earlier
runs). This stays within the "everything under /home/UKE" rule; no redirection
is done mid-bringup because changing HOME semantics could alter app behavior.

## Agent desktop

Restarted 2026-12-23 via `~/.local/bin/agent-start`: headless Hyprland on
HEADLESS-0, wayvnc listening on 127.0.0.1:5900, everything pinned to cpu0-2.
Ready for the Safari window stage.

## libsqlite3.dylib (run70-72)

Blocker named in run71: `_sqlite3_open_v2` (SafariCore `-[WBSSQLiteDatabase
_openWithFlags:useLock:vfs:error:]` +0xc97b8 called stub `0x107530` ->
__auth_got `0x1b4308`). No libsqlite3.dylib existed anywhere in the guest set.

- Downloaded the SQLite 3.55.0 amalgamation (aria2c -x16).
- Built arm64 Mach-O with clang -target arm64-apple-macos11 against
  scion/sdk (script tmp/build-sqlite-arm64.sh, output tmp/sqlite-build/).
- Fixes found by trial builds:
  - `_malloc_create_zone`/`_malloc_set_zone_name` undefined -> the Apple zone
    allocator is disabled with `-DSQLITE_WITHOUT_ZONEMALLOC` (plain malloc).
  - `_fsctl` undefined (from `_afpLock`) -> AFP locking style compiled out
    with `-DSQLITE_ENABLE_LOCKING_STYLE=0`.
  - The SDK is under scion/sdk, not the repo root.
- Defines: THREADSAFE=1, OMIT_LOAD_EXTENSION, WITHOUT_ZONEMALLOC,
  ENABLE_LOCKING_STYLE=0, FTS3/FTS4/FTS5 (+parenthesis), COLUMN_METADATA.
- 283 sqlite3 symbols exported; all 75 sqlite3 imports Safari has attempted
  (tmp/sqlite3-needed.txt, from the exit traces) are covered.
- Installed as scion/bin/lib/libsqlite3.dylib (bin/lib is a symlink to
  squashfs-root/usr/bin/lib). Loader maps deps by exact basename (dyld.cpp
  locate()), install_name /usr/lib/libsqlite3.dylib.

## Working directory consolidated (2026-12-23)

Per user request everything now lives under `/home/UKE/safaribringup/`:
`/home/UKE/uke-work/safari-quest` moved to `/home/UKE/safaribringup/safari-quest`
(mv is a rename on the same filesystem; no data copy), `metal-investigation`
moved alongside it, and this document moved from ~/Downloads. Scripts were
updated to the new absolute paths. Older paths quoted in this log refer to the
same files at their previous location. `~/Library` was left in place (shared;
it also holds another agent's HexFiend plist) - future Safari runs use
`HOME=/home/UKE/safaribringup` so new app data lands inside the working dir.

## Verifier findings merged (sqlite step)

- B (build recipe): guest dylibs use `-target arm64-apple-macos11 -O2
  -fno-stack-protector`, `-isysroot scion/sdk/darwin` (hosted lib, no
  -ffreestanding), link `ld64.lld -dylib -arch arm64 -platform_version macos
  11.0 11.0 -install_name /usr/lib/libsqlite3.dylib`. Recommended extras over
  the current build: `-DSQLITE_OS_UNIX=1 -DSQLITE_ENABLE_RTREE
  -DSQLITE_ENABLE_UPDATE_DELETE_LIMIT -DSQLITE_MAX_VARIABLE_NUMBER=500000` and
  link `-compatibility_version 9.0.0 -current_version 355.0.0` (Safari records
  compatibility 9.0.0). WebCore installs its own lookaside/malloc config at
  startup (SQLITE_CONFIG_LOOKASIDE 0xd, SQLITE_CONFIG_MALLOC 4) - keep
  THREADSAFE=1 and support of those configs.
- C (VFS coverage): basic open/read/write/pread/lseek/stat/mmap are real.
  Real risks: fcntl F_GETLK/F_SETLK are no-ops (WAL -shm init can never succeed,
  hot journals are never recovered), readlink always fails (opens through
  symlinked paths fail), fsync is a no-op (durability only). malloc_zone_* and
  gethostuuid/fsctl are avoided by SQLITE_WITHOUT_ZONEMALLOC and
  SQLITE_ENABLE_LOCKING_STYLE=0.
- A (loader): dependencies are located by exact basename in bin/lib
  (dyld.cpp locate()); install_name is not consulted for loading. A new
  libsqlite3.dylib needs no registry entry.

## run73: the move broke absolute symlinks (fixed)

After moving the tree, run73 loaded only the main executable and libSystem,
then exited 1 with `_SafariMain` missing. Cause: 20 symlinks in the tree (e.g.
scion/bin/WebPrivacy.dylib and other framework dylibs) were ABSOLUTE links into
/home/UKE/uke-work/safari-quest. With the old path gone, locate()'s stat() failed,
each dependency silently fell back to libSystem, and Safari.framework (the real
exporter of _SafariMain) was never loaded. Fixed by rewriting every symlink whose
target starts with the old path (all 20 now resolve). Lesson: after moving the
working directory, check symlinks - the loader's fallback is silent.

## __NSArray0__ corruption (run75-77)

The nib-load exception resolves to `+[NSHTTPCookieStorage sharedHTTPCookieStorage]`
fast-enumerating `[NSArray arrayWithContentsOfFile:] ?: @[]`. A diagnostic
`countByEnumeratingWithState:` on NSString (temporary, in NSString.m) printed

    SCION_ENUM: fast enumeration on NSMutableString len=5 from 0x10023d688
                NSArray0=NSMutableString selfIsIt=1 NSDictionary0=NSDictionary content=en_US

so the enumerated object IS the global `__NSArray0__`, and that global holds an
NSMutableString "en_US" at that point. run76 added a load-time print:
`SCION_LOAD: NSArray0=NSArray NSDictionary0=NSDictionary` - correct at load, so
something overwrites the 8-byte global during the run with a pointer to that
mutable string (its neighbour __NSDictionary0__ stays intact). run77 traces the
creation of the "en_US" mutable string with its caller address.

Also waiting in the queue after this: run74/75 exit in WebKit+0x616038
(checkSandboxRequirementForType) through stubs 0x1044010/0x1044bd0.

## run85: array-singleton fixed; next stop sandbox_check

Making `__NSArray0__`/`__NSDictionary0__` deallocs no-ops (immortal, like Apple's)
removed the fast-enumeration-on-string failure: run85 has zero SCION_ENUM hits.

New exit (run85): `exit hostcall x0=dd7e6 pc=10e0f0084 lr=10bc36038` - lr is
WebKit+0x616038, in WTF's call_once proxy for
`WebKit::checkSandboxRequirementForType(MediaPermissionType)`:

    616028: bl stubA        ; GOT 0x14973c8 -> _getpid        (x0 = 0xdd7e6 = pid)
    61602c: mov x1, #0
    616030: mov w2, #0
    616034: bl stubB        ; GOT 0x14979b0 -> _sandbox_check
    616038: cbz w0, +0x50

`_sandbox_check` was unimplemented -> Scion's exit thunk -> exit(pid & 0xff).
Stub mapping decoded from chained fixups with tmp/gotbind.py (8-byte stride on
this arm64e binary; the first attempt was off by one 16-byte auth stub).
Fix: guest libSystem now provides `sandbox_check(...) = 0` (unsandboxed) and a
no-op `sandbox_apply`.

## run86: sandbox_check fixed -> TCC dlopen assert

run86 got much further (8816 log lines vs 5322; many more images initialized)
and no longer exits at WebKit+0x616038. New end:

    scion: arm64 exception 8 at pc=10b94d994   (WebKit+0x32d994)
    [scion] exit(125)

That pc is a deliberate `brk #0xc471` (WTF CRASH) in
`__ZN6WebKit10TCCLibraryEb_block_invoke`: WebKit dlopens
"/System/Library/PrivateFrameworks/TCC.framework/TCC" and asserts when the
handle is NULL - TCC.framework does not exist in our tree.
Fix: built a stub TCC.framework/TCC (tmp/tcc-stub/TCC.c,
tmp/build-tcc-arm64.sh) exporting TCCAccessPreflight/Request/
CheckAuditToken/SetForBundle/CopyInformationForBundle with permissive
semantics (no TCC subsystem under Scion), installed into safari-18.6.

## TCC framework stub (runs 87-89)

- locate() maps absolute /System paths to scion/bin/lib/<leaf>.dylib (never to
  the Safari tree), so the stub TCC must live at scion/bin/lib/TCC.dylib.
- run88: TCC handle loaded; next brk was dlsym(tcc, "kTCCServiceMicrophone")
  returning NULL -> stub now exports the kTCCService* constants (real constant
  CFStrings via -fconstant-cfstrings, linked against Foundation) plus
  TCCAccessPreflight/Request/CheckAuditToken/SetForBundle/CopyInformationForBundle
  (permissive: no TCC subsystem). tmp/tcc-stub/TCC.c, tmp/build-tcc-arm64.sh.
- run89: no TCC crash. New exit: _os_feature_enabled_impl unimplemented
  (WebKit+0x4364e8, defaultRemoveBackgroundEnabled call_once). Added to
  libsystem.c returning 0 (features disabled).

## Advisory locks (in progress)

fcntl F_GETLK/F_SETLK/F_SETLKW and flock were no-ops. Added hostcall X(lock)
(host_linux.cpp hc_lock: Darwin struct flock <-> Linux flock, lock type mapping
1/3/2 -> F_RDLCK/F_WRLCK/F_UNLCK, F_GETLK result written back in Darwin layout;
flock passes straight through). libsystem.c now routes to it. Requires a host
(bin/scion) rebuild + libSystem rebuild (HC_COUNT grew at the end, so all old
indices are unchanged; the preserved x86_64 libSystem slice is stale - arm64
only).

## Repaired truncated sources

An interrupted write (the session server restarted mid-work) had left two files
cut off mid-statement, which broke all host compiles in confusing ways:
- scion/src/hostcalls.h ended inside `struct dspawn { ... action` (restored the
  tail: `actions; int32_t nactions, search, close_others, pad; };` + the
  D_WNOHANG enum).
- scion/src/libsystem.c ended in `int __darwin_chec` (restored
  `int __darwin_check_fd_set_overflow(...)`).
A scan of every git-modified file (last line vs HEAD) now reports no suspects.
The host build error "expected unqualified-id at end of input" in ui_linux.cpp
was a cascade of the unterminated struct, not a ui_linux.cpp bug.

## run90: exit=0 that was not success

`exit hostcall x0=11b000600 lr=108ed9b4c` - x0 is the PowerObserver `this`
pointer (heap), so status 0 was the low byte of a pointer, not a real exit 0.
lr = WebCore+0x28d9b4c in `WebCore::PowerObserver::PowerObserver(WTF::Function&&)`:
it calls `IORegisterForSystemPower(this, &port, callback, &notifier)` (GOT
0x365a150, resolved with tmp/gotbind.py on tmp/WebCore.arm64e - WebCore is
arm64e, not arm64). Unimplemented -> exit thunk.

Fix in guest libSystem: IORegisterForSystemPower returns root port 0 (callers
skip IONotificationPortSetDispatchQueue thanks to the `cbz w0`), plus no-op
IODeregisterForSystemPower / IONotificationPortSetDispatchQueue /
IONotificationPortDestroy / IONotificationPortGetMachPort / IOAllowPowerChange /
IOCancelPowerChange - this machine never sleeps.

Reminder: "safari exit=0" must always be checked against the exit-dump x0 -
pointer low bytes masquerade as success.

## run91-92: SIGSEGV in objc_msgSend with a stub-code receiver

After the IOKit power stubs, run91 crashed: `arm64 SIGSEGV pc=100337e0c
addr=d65f03c0d4000201` - libobjc objc_msgSend+4 (`ldr x16, [x0]`). The receiver
x0 (and x22) equals the *contents* of the missing-import stub
(`svc #16; ret` = HC_exit thunk), so some import GOT slot bound to
g_missing_stub is being dereferenced twice (pointer-to-pointer) and the result
is messaged as an object. run92 with SCION_CRASH_REGS confirmed the same
x0/x22, x16=objc_msgSend, and a frame chain starting at WebKit+0x70c878
(WebProcessPool::platformInitialize / registerNotificationObservers area).
Hunting the reader of the stub address with a read watchpoint (run93).

Side observation from the trace: SQLite opens literal paths like
`file::memory:`, `file::memory:-wal`, `file::memory:-shm` - the amalgamation was
built without SQLITE_USE_URI (Apple's system SQLite enables URI filenames), so
URI-style in-memory DBs become junk files under cwd. Fix later by adding
-DSQLITE_USE_URI=1 to tmp/build-sqlite-arm64.sh (do not rebuild while a run is
using the dylib).

## run94-100: chained-pointer bitfields corrected, NSSpellChecker data imports

Static decoding of WebKit's chained fixups was misleading until the arm64e
bitfield layout was re-checked against Apple's dyld headers: for chained
pointers **bind is bit 62 and auth is bit 63** (the earlier gotbind.py note had
them swapped). With the corrected decode, GOT 0x1498230 is a *bind* with
ordinal 0x1845 = `_NSSpellCheckerDidChangeAutomaticTextReplacementNotification`
(0x14984e0 = `__NSConcreteStackBlock`).

Mechanism of the run91-92 crash: for a data import the compiler emits
`ldr x8,[GOT]` (address of the imported variable) and later `ldr x0,[x8]` (its
value). When the import is unresolved the GOT slot holds g_missing_stub, so x0
becomes the stub's *code bytes* (`d65f03c0d4000201`) and objc_msgSend faults in
`ldr x16,[x0]` - exactly the observed pc/addr pair.

A resolve() trace filtered on "NSSpellChecker" (run99) showed TextReplacement
resolving to Foundation, but four sibling constants still "-> missing":
DashSubstitution, QuoteSubstitution, SpellingCorrection, TextCompletion.
Foundation now exports the whole NSSpellChecker notification family
(more.m: TextReplacement, DashSubstitution, QuoteSubstitution,
SpellingCorrection, TextCompletion, Capitalization, PeriodSubstitution).
`_OBJC_CLASS_$_NSSpellChecker` itself resolves to NULL (policy) - nil class
messages are no-ops, acceptable until something needs a real checker.
run100 is the verification run.

## run100-101: the data-import crash chain, ddscan, compat.m

run100 still crashed at the same pc after all NSSpellChecker constants were
provided, so the culprit was another data import. Ground truth from the crash
dump: pc = libobjc.A.dylib `objc_msgSend+4` (`ldr x16, [x0]`), x1 = selector
"copy" (string at libobjc __cstring +0x88c0), x0 = x22 = d65f03c0d4000201 (the
exit stub's code bytes), x30 = Foundation
`-[NSNotificationCenter addObserverForName:object:queue:usingBlock:]+0x48`.
That method does `ldr x1, "copy"; mov x0, x22; bl objc_msgSend` - so the
*direct caller* was clear but the WebKit side needed the exact slot.
Disassembling WebKit's registerNotificationObservers block showed
`adrp x8, 0x1498000; ldr x8, [x8, #0x1c0]; ldr x24, [x8]` - a double deref of
GOT 0x14981c0, which decodes (bind bit 62) to
`_NSPreferredScrollerStyleDidChangeNotification`, exported by no image: the
slot holds the exit stub, so x24 = stub code bytes, which
addObserverForName: copies -> crash.

Instead of fixing constants one crash at a time, tmp/ddscan.py scans a thin
arm64 Mach-O for every `adrp; ldr GOT; ...; ldr [xN]` double-deref pattern,
maps the GOT slots through chained fixups (bind/auth bitfield as above) and
reports imports missing from tmp/allexports.txt (defined symbols of every
scion/bin/lib dylib, 511k). WebKit has 594 such double-deref data binds, 189
missing. Most are string constants, so src/foundation/compat.m now defines
172 of them (NSString values = their own names; real values for
CATransform3DIdentity, NSViewNoIntrinsicMetric, NSURLSessionTaskPriority*;
C strings for SANDBOX_*/XPC_ACTIVITY_*). Skipped: class imports (NULL policy),
xpc/nw objects, webrtc vtables, kCFNull, __NSDictionary0__struct,
_objc_deallocOnMainThreadHelper. compat is added to the Foundation build list.
Note: a background run once reported exit=139 and later exit=125 for the same
job with its log file missing; a clean rerun (run102) is the source of truth.

## run102-103: BRK in WebCore's MediaAccessibility soft-link

With compat.m in place the SIGSEGV is gone; run102 instead died with
`arm64 exception 8 at pc=108d09c5c` (exit 125). dynarmic's A64 exception enum
has 8 = Breakpoint, and pc maps to WebCore+0x26f9c5c = inside
`WebCore::MediaAccessibilityLibrary(bool)_block_invoke` - the dlopen helper
BRKs when /System/Library/Frameworks/MediaAccessibility.framework/MediaAccessibility
cannot be opened. Nothing in the tree ships it. WebCore dlsyms 21 MA*
functions (MACaptionAppearance{Copy,Get,Set,Add,Is}*, MAAudibleMedia*), so
tmp/mediaaccess-stub/MediaAccessibility.c now provides permissive versions
(NULL for copy functions, automatic display type, opacity 1.0, relative size
1.0) built by tmp/build-mediaaccess-arm64.sh and installed as
scion/bin/lib/MediaAccessibility.dylib (locate() maps the leaf name there).
run103 is the verification run.

## run104-105: WebPrivacy wants XPC; minimal libxpc added

run104 got past MediaAccessibility (stub loaded, 19 exports) and ended in the
loud exit thunk: `exit hostcall x0=10018002e ... lr=1001624e4`. Mapping those
against run104's image bases: lr is WebPrivacy+0x24e4 =
`WebPrivacy::Client::ensureConnection()`, and x0=WebPrivacy+0x2002e is
__cstring "com.apple.WebPrivacy.Service" - i.e. the first missing call was
`xpc_connection_create_mach_service(name, queue, flags)`.
The Safari process imports 97 XPC symbols (tmp/xpc-missing.txt), so scion/src/xpc.c
now implements a minimal libxpc: tagged arena-allocated objects (never freed),
real dictionaries/arrays/strings/data/scalars, inert connections (event handler
stored, never invoked; send-with-reply delivers xpc_error_connection_invalid),
no-op activities/transactions, the _xpc_type_* objects and error singletons.
It is compiled into libSystem by tmp/build-libsystem-arm64.sh (xpc.o added; all
taskset lines normalized to cpu0-2). run105 is the verification run.

## run106-108: XPC objects must be ObjC objects

run106 linked the xpc shim and moved the failure to a SIGSEGV at
libobjc `__scion_objc_lookup+0xc58` (`ldr x8, [x19, #0x20]`, addr=0x2a) with
selector "retain". x19 (the class) was 0xa - which is exactly the xpc object's
`kind` field (K_CONN=10) read as an isa: on Darwin, XPC objects are ObjC
objects (OS_xpc_connection/OS_object), so WebKit legitimately sends
retain/release to them. Fix: struct xpc_object starts with `void *isa`, and
ensure_class() lazily registers "OS_xpc_object" (subclass of NSObject) with
retain/release/autorelease/dealloc/copy/copyWithZone: methods - retain and
copy return self, release/dealloc are no-ops because arena objects are
immortal. Error singletons get the same isa. run108 verifies.

## run108-113: resolving objc runtime entry points from libSystem without a link edge

The OS_xpc_object class fix needs objc runtime entry points (objc_getClass,
objc_allocateClassPair, ...) inside libSystem, but libSystem cannot link
against libobjc (dependency cycle). Attempts:
- plain extern: ld64.lld error undefined symbol;
- __attribute__((weak)): same error - it is not a weak reference;
- weak_import: object shows "(undefined) weak external", lld still errors;
- -U <symbol> and -undefined dynamic_lookup: **ld64.lld 22.1.8 segfaults**
  (same bug class as the earlier dynamic_lookup crash).
Final approach: xpc.c declares dlopen/dlsym (already exported by libSystem)
and resolves the five objc functions at runtime from libobjc.A.dylib. No
undefined symbols at link time. run113 verifies.

## run113-114: XPC isa fix works; next blocker is a loud-exit import

run113: libSystem rebuilt with xpc.c resolving objc entry points via
dlopen/dlsym. The OS_xpc_object crash is gone - Safari now runs far deeper
(WebInspector registered, SafariCore blocks executing) and exits through the
loud-exit thunk for an unimplemented import instead of crashing.

Decoding: exit hostcall x0=0x10ea9f3b8 pc=0x10e290084 lr=0x102783790.
- caller = block `__62+[NSBundle(SafariCoreExtras) safari_templateApplicationBundle]_block_invoke`
- it calls the auth stub SafariCore+0x1065b0, whose chained-fixup GOT slot
  (__AUTH +0xb30, raw 0xc009000000000313: auth=1 bind=1) is import ordinal 787
  = `__LSTemplateProxyApplicationGetApplicationInformation` (LaunchServices).
- no shim exports it, so resolve() gave the loud-exit thunk; the thunk called
  exit(x0) with x0 still holding a CF object pointer -> exit status 184.
Fix: implement __LSTemplateProxyApplicationInitialize and
__LSTemplateProxyApplicationGetApplicationInformation in stubs.c
(outputs NULL, status 0; the caller handles a NULL URL by logging). run114.

## run115-116: first clean exit, then SecTaskGetCodeSignStatus

run114 repeated run113's exit - the stub C names were off by one underscore:
the Mach-O import `__LSTemplateProxy...` needs the C identifier
`_LSTemplateProxy...` (one underscore). With the names fixed, run115 exits
cleanly (x0=0) but still through the shared missing-import thunk
(pc=0x10e290084), now from WebKit `currentProcessIsPlatformBinary()`
(WebKit+0x41de78) via the auth stub WebKit+0x102f2f0 -> GOT 0x148cd28 ->
import `_SecTaskGetCodeSignStatus` (libordinal 40, Security).
The caller extracts bit 26 of the result (platform binary flag). Added
`SecTaskGetCodeSignStatus` returning 1 (CS_VALID, platform bit clear - honest:
we are not an Apple platform binary). run116 checks the next step.

Reusable helper: tmp/gotdecode.py <thinned-macho> <GOT vaddr> decodes a
chained-fixup GOT slot to its import name.

## run117-118: Mach port allocation is the next gate in ProcessLauncher

run117: with kdebug_trace implemented, the guest BRKs (exception 8) at
WebKit+0x763808. The brk #0xc471 is a WTF crash path taken from
`cbnz w0, 0x763808` at WebKit+0x762d28 right after a call to the auth stub
WebKit+0x1044150 -> GOT 0x1497468 -> import `_mach_port_allocate`
(task = *global (0x203 self), right = 1 RECEIVE, &name).
Our stub returned KERN_FAILURE, so WebKit RELEASE_ASSERTed.
Fix: mach_port_allocate hands out unique fake names (counter from 0x1000)
and mach_port_insert_right returns KERN_SUCCESS, matching the existing
minimal port model (mach_task_self_ = 0x203, deallocate = no-op). run118.

## Import gap inventory (run113, subagent analysis)

5844 unimplemented-import lines = 2507 unique symbols. Top groups: Swift
mangled 806 (SwiftUI 246, CryptoKit 147, AppIntents 146...), Foundation/AppKit
303, CoreGraphics 213, ICU 198, CoreText 131, IOKit/IOSurface 83, Security 76,
CoreAnimation 62, libxml2 54, CommonCrypto 52, CGS/SkyLight 37 (window server -
startup critical), LaunchServices 32, UTI 28, Mach primitives 25, sandbox 22,
Carbon/HIToolbox 22, os/signpost 19. CFRunLoop*, NSApplication/NSWindow/NSMenu
class symbols are NOT in the gap list - core AppKit/run loop entry points are
already implemented; the gaps are window-server/event/input plumbing,
constants, and framework internals.

## run119-126: sandbox extensions, accessibility, NSScreen methods

WebKit now gets deep into app startup (no more import gaps on the main path):

- run119: `mach_port_request_notification` was the gate in ProcessLauncher.
  Fixed earlier as a no-op success in `stubs.c`.
- run120: SIGSEGV `addr=1` at WebKit+0x424890 - `sandbox_extension_issue_*`
  callers treat the return as a NUL-terminated token string (`ldrb w8,[x0]`),
  not an int handle. Fixed in `libsystem.c`: issue_* return a fresh
  malloc'd "scion-sandbox-extension" token, consume returns handle 1,
  release returns 0. Whole family added next to sandbox_check/apply
  (consume, issue_file/generic/mach/iokit_registry_entry_class + _to_process).
- run121: `-[BrowserApplication accessibilityAttributeValue:]` unrecognized
  selector. Added the NSAccessibility informal protocol defaults as an
  NSObject category in `appkit/misc.m` (attributeValue/Names/settable/
  parameterized/actionNames/performAction/isIgnored/focusedUIElement/hitTest).
- run122: `-[NSScreen colorSpace]` -> sRGBColorSpace (app.m).
- run123: `-[NSScreen depth]` -> 0x210 (32-bit RGB); local `typedef int
  NSWindowDepth` since the SDK headers lack it (app.m).
- run124: exit hostcall x0=0x210 - decoded the WebCore stub: missing
  `NSBitsPerPixelFromDepth` (loud exit thunk). Added it (and
  NSBitsPerSampleFromDepth/NSNumberOfColorComponentsFromDepth) in app.m.
- run126: `-[NSScreen canRepresentDisplayGamut:]` -> decoded all
  objc_msgSend stubs in WebCore collectScreenProperties: canRepresent (P3 -> NO,
  sRGB -> YES) and preferredVideoRangeForDisplays: (-> 0, no HDR) both NSScreen.

## run127: clean exit(0) through a missing _CGDisplayUsesForceToGray

AppKit rebuilt with the run126 fixes (canRepresentDisplayGamut: -> sRGB only,
preferredVideoRangeForDisplays: -> 0). run127 no longer crashes: it ends in a
clean `exit hostcall x0=0`.

- SCION_TRACE=1 shows 2491 unique unimplemented imports bound so far (os_activity,
  signpost, UTType, sandbox, qtn_proc, Swift/WebRTC symbols...).
- Decoding the exit: WebCore collectScreenProperties at 0x128da68 calls an auth
  stub for _CGDisplayUsesForceToGray (GOT slot 0x3658f50). The symbol is
  unimplemented, so the slot holds the loud-exit thunk (exit(x0)); x0 was 0
  (canRepresentDisplayGamut returned NO), hence a silent-looking exit(0).
- Misattribution lesson: llvm-objdump prints `bl 0x... <symbol+offset>` and the
  annotation is NOT the target. Always decode the bl operand address
  (0x3174760 was the NSBitsPerSampleFromDepth stub, but the actual call was
  `bl 0x3171fa0` -> slot 0x3658f50). Verify slot = x17 at the hostcall.
- Next: implement _CGDisplayUsesForceToGray (return false) in appkit/cg.m, and
  consider extending the return-0 policy from _CF* to _CG* display queries.
- Repo: forked upstream to saksham-991/scion; work branch `safari-bringup`;
  docs synced via scripts/sync-fork.sh (docs/safari-bringup.md).

## run128-130: CG display batch, OpenGL.framework dlopen

- run128: past canRepresentDisplayGamut, exit x0=1 at collectScreenProperties
  (lr 0x128da78) through the _CGDisplayIDToOpenGLDisplayMask stub.
- Decoded every `bl` in collectScreenProperties: imports are CFRetain/CFRelease,
  CGDisplayIDToOpenGLDisplayMask, CGDisplayScreenSize, CGDisplayUsesForceToGray,
  NSBitsPerPixelFromDepth, NSBitsPerSampleFromDepth, objc_enumerationMutation,
  objc_msgSend. Added CGDisplayUsesForceToGray (false), CGDisplayIDToOpenGLDisplayMask
  (1u << (id-1)) and CGDisplayScreenSize (points -> mm) to appkit/cg.m.
- run129: dynarmic exception 8 = BRK at WebCore+0x25f3ac. Despite brk #0xc471
  (Apple's ptrauth-failure immediate), it is not a PAC failure: the block
  PAL::OpenGLLibrary dlopens /System/Library/Frameworks/OpenGL.framework/OpenGL,
  gets NULL and traps. Lesson: subtract carefully (0x1069ef3ac - 0x106790000 =
  0x25f3ac, not 0x5f3ac) and cross-check the image map from a SCION_TRACE run.
- Fix: new appkit/opengl.m shim exporting the five CGL entry points WebKit
  soft-links (CGLChoosePixelFormat, CGLReleasePixelFormat, CGLQueryRendererInfo,
  CGLDescribeRenderer, CGLDestroyRendererInfo) backed by one fake renderer and
  pixel format; bin/lib/OpenGL.dylib is linked with ld64.lld
  (tmp/build-opengl-arm64.sh) and located by basename through dyld.cpp locate().

## run134-135: no window yet - launch crawls in JIT compilation, not the run loop

- run132 survived 240 s and run133 looked like "idle in the run loop": wrong conclusion.
  SCION_THREAD_DUMP=15 (run134) shows the main guest thread still inside
  _mw_load_main_nib <- _NSApplicationMain <- SafariMain - the launch sequence never
  finished - and it "does not stop" at a block boundary for a full second at every dump
  (15/30/45/60 s), with slow accesses frozen at 449499 while instructions compiled
  rises slowly.
- gdb on the host (as root, so ptrace_scope does not matter) shows the guest main
  thread inside ArmEnv::MemoryReadCode -> host_mem_query -> maps_load ->
  fgets(/proc/self/maps): JIT compilation of launch code spends nearly all its time
  re-parsing the maps file. Worker threads were ordinary futex waits; one guest thread
  sat in hc_sleep (the CFRunLoopRunSpecific stub's 50 ms nanosleep).
- Cause: host_mem_query reloaded /proc/self/maps whenever >64 memory changes were
  pending. Launch code maps/unmaps constantly, so after the first 64 changes every
  single code read re-read and re-parsed the whole file.
- Fix (src/host_linux.cpp): reload only when the cached map may be stale for this
  address - a miss, a dirty overlap or a no-read answer, which the existing two-pass
  loop already retries after maps_load. 65536 bounds the dirty list. Rebuilt bin/scion
  with HOST_ONLY=1 JOBS=3 pinned to cpu0-2.
- Lesson: "does not stop" in the thread dump means the thread is in host code outside
  a hostcall - not that it idles. gdb as root is the direct way to the host stack.

## 2026-12-23 evening - checkpoint before UFS read-only risk

- Fixed in Foundation/shims: __NSDictionary0__struct as a real zeroed dictionary object; NSKeyedArchiver coding for CKRecordZoneID/CKRecordID/CKRecord; indexesOfObjectsPassingTest:, objectsAtIndexes:, enumerateObjectsAtIndexes:options:usingBlock:, NSUserDefaults objectForKey:inDomain:, FCSafariHasWebSiteRestrictions=0, PAMarkOperationStart/End no-ops.
- dyld: Accounts.framework dlopen aliased to libSystem (not shipped); nlist fallback for self-imports.
- Crash dumps now report x0,x1,x2,x19,x20,x22 and x1 as string (SCION_CRASH_MEM).
- Latest Safari stop: NSInternalInconsistencyException in AccountsLibrary(), WBSPrimaryAppleAccountObserver.m:13 - investigating whether it asserts on the dlopen handle or a dlsym'd AC* symbol.
- Host issue: UFS "OCS error from controller = 4" storms (MCQ mode) cause ext4 errors and read-only remounts; tracked in MCC45TR/uke-linux#20. scion binary was truncated to 0 bytes by a read-only window and was rebuilt.
- All scion source changes committed and pushed: saksham-991/scion safari-bringup 2747ee9.

## 2026-12-23 late evening - UFS stabilization, rebuilt binary, next assertion cleared

Host/UFS:
- `ufshcd-qcom` "OCS error from controller = 4" storms in MCQ mode caused ext4
  errors and read-only remounts (tracked at MCC45TR/uke-linux#20). Patched
  both boot slots' kernel cmdline with `ufshcd_core.use_mcq_mode=0`; originals
  saved as `boot_a.backup.img` and `boot_b.backup.img` (patched image staged as
  `boot_a.patched.img`). Serialize heavy disk I/O while validating stability.
- During a read-only window `bin/scion` was truncated to 0 bytes; rebuilt the
  host binary afterwards (runs 207+ use the rebuilt binary).
- Fastboot does not see the device on a direct cable here; a USB hub is
  required for `fastboot devices` to enumerate it.

Guest/Safari fixes landed in 2747ee9 (already pushed to origin safari-bringup):
- Foundation/shims: real zeroed `__NSDictionary0__struct`, NSKeyedArchiver
  coding for CKRecordZoneID/CKRecordID/CKRecord, index-set / predicate
  collection methods, NSUserDefaults objectForKey:inDomain:,
  FCSafariHasWebSiteRestrictions=0, PAMarkOperationStart/End no-ops.
- dyld: Accounts.framework dlopen aliased to libSystem.B (not shipped), plus
  nlist fallback for self-imports.
- Crash dumps now include x0,x1,x2,x19,x20,x22 and x1 decoded as a string
  (SCION_CRASH_MEM).
- Follow-up local working-tree fixes (not pushed with this docs sync):
  `libAccessibility` dlopen aliased to libSystem.B (AX stubs in libSystem) and
  a dlopen-request trace to diagnose framework loads.

Latest stop resolved:
- The `NSInternalInconsistencyException` assertion in `AccountsLibrary()`
  (WBSPrimaryAppleAccountObserver.m:13, seen in runs 209-212) has been
  diagnosed and resolved by a subagent; its scion/src changes are being
  integrated separately (do not push scion source changes from this sync).

Fork bookkeeping:
- `saksham-991/scion` (`safari-bringup`) carries five milestones M1-M5:
  Safari boots under Scion, window on screen, WebKit renders a page,
  YouTube plays video, 4K 60fps YouTube. One tracking issue per milestone.
