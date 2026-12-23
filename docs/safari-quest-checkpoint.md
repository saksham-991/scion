# Safari-on-Scion quest - checkpoint

Updated: 2026-12-22 late evening. Workspace: /home/UKE/uke-work/safari-quest

## Goal
Launch real Safari (arm64/arm64e Mach-O) on this aarch64 Fedora tablet via Scion,
Metal -> Vulkan on Turnip (Adreno 735), CPU executing ARM instructions natively.
Constraints: no /tmp, no reboots, no kernel build/flash, do not break the system.
User demands continuous work and council verification.

## Verified environment facts
- Host: Fedora aarch64, kernel 7.3.1-107, Turnip Adreno 735, Vulkan 1.4.363, Mesa 26.3.2.
- Scion 0.5.2 aarch64 AppImage extracted at squashfs-root/ (guest libs: squashfs-root/usr/bin/lib, 30 dylibs).
- Scion runs darwin-arm64 Mach-O natively: esbuild 0.28.2 --version exit 0.
- GUI+Metal verified: Metal triangle renders correct pixels on Turnip; MTKView window renders 220 frames.
- WINDOW FIX (V2): session env sets SDL_VIDEODRIVER=wayland,x11,windows (hyprland env.lua:13),
  which overrides Scion's X11 hint. Always run GUI apps with SDL_VIDEODRIVER=x11. Hex Fiend window maps.
- Vulkan gap: VK_EXT_external_memory_host missing on Turnip -> Metal buffers copy instead of zero-copy
  (performance only, correctness fine).

## Safari source artifacts (A1, verified no-login URLs)
- Safari Technology Preview 259 DMG (142,928,896 B) downloaded: downloads/SafariTechnologyPreview.dmg
  -> extracted to downloads/stp/pkg/SafariPackage.pkg/payload/Applications/Safari Technology Preview.app
  Contains Safari.framework, WebKit.framework, WebCore, JavaScriptCore, 25 frameworks.
- WebKit arm64 release archive (224,363,196 B): downloads/webkit-arm64.zip, extracted: webkit-archive/Release/
  (MiniBrowser.app, WebKit/WebCore/JavaScriptCore frameworks, XPC services). All thin arm64 (NOT arm64e).
- Full shipping Safari.app: macOS IPSW 25,731,481,818 B or InstallAssistant.pkg 18,009,605,666 B (A4 report has
  URLs and extraction commands). STP binaries are arm64e.

## Key technical findings
- STP main binary and STP frameworks are arm64e (cpusubtype 0x80000002), chained fixups pointer_format=12
  (DYLD_CHAINED_PTR_ARM64E_USERLAND24). Scion's reader only supported formats 2/6 -> patched.
- Scion's interpreter treats PAC instructions as no-ops (src/arm64.cpp ~217), so auth pointers are
  resolved as plain target addresses (no signing).
- Missing symbols vs Scion libs: Safari.framework 2485, WebKit.framework 8000, WebContent XPC 1.
  WebKit is not self-contained: absolute /System/Library paths for most deps; launcher stub sets
  DYLD_FRAMEWORK_PATH=@loader_path/../Frameworks.
- Scion's own WebKit absence is the big structural gap; Apple WebKit open source builds (darling-webkit)
  and the WebKit archive give real WebKit binaries.

## Current work state (2026-12-22 ~23:55)
- Safari/Scion: patched host built at scion/bin/scion. Safari 18.6 loads 43 images then
  SIGSEGV pc=0x100332c28 addr=d65f03c0d4000289 (bad IMP/function pointer) in libobjc+0x2c28.
  PAC instruction emulation IMPLEMENTED in scion/src/arm64.cpp (pauth()): RETAA/RETAB,
  BRAA/BLRAA family, LDRAA/LDRAB (10-bit signed imm, bit 22 = imm<9>, bit 11 = writeback),
  PACGA -> Rd = 0. C1 council verified the semantics against ARM ARM / QEMU / LLVM.
  The libobjc+0x2c28 crash is UNCHANGED after the patch, so it is not an undecoded PAC.
  This CPU has FEAT_FPAC: real AUTIA on unsigned pointers raises SIGILL, so auth must stay emulated.
  Last ObjC trace before crash: NSBundle infoDictionary -> mutableCopy -> addEntriesFromDictionary
  -> objectForKeyedSubscript, then a bad dispatch in Scion's libobjc.
- Agent desktop: second headless Hyprland RUNNING fully isolated - private XDG_RUNTIME_DIR
  /home/UKE/.ha/rt (0755->700), private D-Bus, output HEADLESS-0 1920x1080@60, instance PID 65725.
  Uses a private patched libaquamarine (deps/aquamarine-src, build deps/aquamarine-build,
  SONAME libaquamarine.so.15) with: allocator from explicit render node when no DRM impl,
  drmFD/drmRenderNodeFD fall back to allocator fd, and CDRMBackend::attempt short-circuits
  for render-node-only explicit lists (no libseat/logind contact at all). Env
  AQ_DRM_DEVICES=/dev/dri/renderD128, AQ_NO_KMS_REQUIREMENT=1. EGL/GBM on render node =
  freedreno FD735 (proven); the instance holds ONLY renderD128 fds, zero card1.
  Helper pipeline in ~/.local/bin: agent-start / agent-stop / agent-run / agent-shot /
  agent-input / agent-status. wayvnc bound to 127.0.0.1:5900 (output HEADLESS-0).
- vkmark INSIDE agent desktop on Turnip Adreno 735 (Mesa 26.3.2): cube fullscreen 6295 FPS,
  vertex 4821, texture 4037, clear 11696. Screenshots: ~/Downloads/agent-vkmark-test.png
  (1920x1080 cube), agent-desktop-terminal.png, vkmark-clear.png, agent-desktop.png.
- Metal 4K playback in agent session (tmp/window4k.m, 900 frames, drawable 3840x2160 through
  CAMetalLayer -> metal2vulkan -> Turnip, window on the agent's own Xwayland :1): 59 fps,
  METAL 4K PLAYBACK OK; capture ~/Downloads/agent-metal4k-playback.png.
- INCIDENT 2026-12-22 23:35: UFS controller (ufshcd-qcom) OCS fatal errors under heavy I/O;
  machine wedged, user forced reboot. Also Adreno HFI firmware timeout at 23:16 under GPU load.
  Rule going forward: serialize disk work, idle I/O priority, low build parallelism, no
  parallel dnf+build+journal scans, no GPU stress outside the isolated session.

## Council sessions (user wants cross-relay)
- A1 Safari sources: DONE. A2 Scion internals: running. A3 deps map: running. A4 extraction: DONE.
  A5 Metal path: running. A6 prior art: DONE. D1 Darling feasibility: running.
  V1 build recipe: DONE. V2 window blocker: DONE. V3 Metal/Turnip: DONE.
  W1 framework audit: DONE. W2 version gates: running. P1 fixup layout: running. P2 build prereqs: running.
  P3 PAC no-op: running.
- Automations: "NEVER STALL watchdog" (every 5 min) and "COUNCIL relay - verify before execute", both expire in 10 h.

## Prior art (A6)
- XNULinux runs real Safari but needs kernel modules + reboot + a Mac (excluded here).
- Darling builds Apple WebKit and renders pages; Safari.app dies on private Safari.framework; GUI weak.
- x86sim runs iOS Simulator Safari on x86_64 only. Wine only ran ancient Windows Safari.
