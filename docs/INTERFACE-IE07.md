# Interface Engine IE07 — Lotus II consolidated qualification

14 December 2026. Lotus remains on the progressive 0.27 qualification sequence; Interface Engine 0.7.0. No release or installation.

## Sources and scope

- IE06 Lotus `b844f4a93ed2abb89deffd8098ff346cce5a8610` (D9).
- Save Studio and manual integration `35434c8ccbe3e56a28de0161133fdbaf633b9537`, merged with both native build paths preserved.
- Shared [AmigaRecompKit IE07](https://github.com/RetroShopPT/AmigaRecompKit/commit/b3aa0db6e507f361e0c8d124c808dd57f86eb41c), reconciled with INT-03 `e39855a181f2a3233cd5f9585f1044b4a4af04ce`. The two shared interface files are byte-identical.
- The separate ARK INT-03 Original-mode audio consumer is qualified on its own branch, not enabled by this application. The default Lotus core retains its original Paula route. INT-04 has uncommitted parallel work and is not merged or modified. Dev 7 analog driving, enhanced Paula HD, complete game save states, trainers and Trilogy remain separate.

## User experience

Engine Dashboard (Control-0) retains the original six engine cards and adds nine capability rows. When supported, direct buttons create or restore settings backups, open the backup folder or open the offline manual. Each action carries a session/revision-scoped feature ticket and is revalidated against current settings and actual manual catalogue availability. Detached/stale buttons and actions during other modal tools are rejected. The game stays paused during the Studio-to-tool transition; press Esc when ready to resume. The F1 draft path and input neutralization remain unchanged.

Backups include settings, not race progress. Candidate backups use the isolated `Backups/Qualification-IE07` folder. Restore still validates the archive and writes a verified recovery copy before applying it. The user can explicitly select a trusted older settings backup. No automatic migration or deletion of earlier backups.

The English manual is canonical in GitHub; six complete offline editions (EN, PT-PT, ES, FR, IT, DE) are included in the private package. Five private translations are updated from their previously verified revisions, with matching source hashes, D9 Adaptive Bloom and IE07 workflow guidance. The original translation directory is untouched. No independent linguistic review is claimed.

The package uses a separate bundle identifier `com.retroshoppt.ultimatelotus2.studio.ie07` and isolated preferences. No ADF is bundled. Sparkle update policy remains disabled for this candidate.

## Validation

MacBook Pro M1 Pro, macOS 27.3. Apple Silicon arm64. Musashi 313ebf1, Sparkle 2.10.1, same private 8,725-site AOT profile as IE06/D9.
- Shared kit targeted interface checks: exit 0. Includes scoped feature tickets, old revisions, IE04/05/06 compatibility and AppKit/SwiftUI typechecks. Full INT-03 gate is historical; not repeated for this merge.
- Lotus portable suite: exit 0. 66,189 navigation, 17,534 dashboard, 58,044 Quick Settings and 814,687 interaction assertions; real adapter guards and capability change tests.
- Lotus native `make preview-hybrid-check`: exit 0. Native Dashboard nine capabilities and four guarded actions, settings backup format and restore, AppKit F1 overlay and real adapter, controller editor, Metal D9, offline stereo audio, HID parsers and update policy.
- Manual generator tests and six-language catalogue generation: PASS, 13 chapters per language. Packaged app ad hoc signature and no ADF verified. Native WebKit load, search and zoom/reset: 6/6 PASS.
- Accelerated private PAL race on packaged app: exit 0. 3,128 fields, 2,008 valid, 391 presentations, 0 render errors, input mask 31, 2,998,058 PCM frames, 2,283,572 nonzero, 0 drops, 48,369,142 native / 48,369,906 fetched. Same observed counters as IE06. The scripted race does not exercise manual dashboard actions during play.

Warnings inherited from AVAudioEngine, linker and synthetic invalid PDF remain. No physical 1P/2P controller validation, manual modal transition or restore during live gameplay, visual manual review, sustained 120 Hz, physical HDR, audible fidelity, iPadOS build or measured performance improvement is claimed.

Next: reconcile with INT-04 once committed and qualified; use the shared ARK consumer and Dev 7 with actual game adapters; add only verified capabilities; reuse navigation for Trilogy.
