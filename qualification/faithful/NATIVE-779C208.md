# Native qualification — 2026-12-29

Experimental consumer input commit: `31375460464d9ac916ba95ea4a823efb870bc047`.
Faithful: `779c208de8d43636b63fea4cd2e90d9bac1a8d1d`. All dependency pins in the README were checked against clean worktrees.

## Completed
- Apple Silicon MacBook Pro: native arm64 executable, isolated signed experimental package; strict signature verification, no bundled disk or Sparkle. All seven dual-engine adapter checks and 23 IE17 source pin checks passed.
- Native configuration (eight checks), backup (two), Quick Settings (two) passed. Two-port test: 1,024 pairs per standard, 3,072 reads and 3,072 writes, identical to the Linux-02 preflight. PAL 32,223,117 retired; NTSC 27,117,225 retired.
- WINDOWS-01 independently verified source/header digests and used LLVM-MinGW Clang 23.1.8: 400 fields PAL/NTSC at caps 8 and 256 matched exactly. PAL 6,294,043 retired and 226,636,800 ticks; NTSC 5,296,799 retired and 190,736,000 ticks. Both had 200 IRQ acknowledgements and 600 stack writes. The two-port matrix reproduced the native and Linux counts.
- Stable installation 0.40.1 build 41 was not replaced or launched; its Info.plist hash before and after the package/configuration tests matched. C14 remains the default; Musashi remains available. No update channel change.

## Scope and limits
The build uses the existing pinned ARK host/audio and NC13 runtime, not a merge of the separate AS-04 policy branch. The linker reports reduced alignment of `__DATA,__common`; an existing deprecated file-type API and an AppKit sandbox extension warning were observed without test failure. Race, sustained presentation and hardware qualification are separate gates; this record does not claim their success. No private game data, captures or traces are included. Keep the stable release unchanged.
