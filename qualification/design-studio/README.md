# Ultimate Lotus 2 · Progressive 0.39 (39)

This single-title build starts from the [Monica HD 0.36.1 integration](../monica-hd/README.md). Keep its engine, audio, CPU and updater dependencies. Set DESIGN_STUDIO_SOURCE to interface-engine/InterfaceDesignStudio.swift from [AmigaRecompKit DS01](https://github.com/RetroShopPT/AmigaRecompKit/commit/918a71fcac09885212e0566d9603e368e66fb10a). The expected SHA-256 is 9b73263725d028703ba8e5fc0cdbfd8c26036ac13d35a7ddf58e61daa56621d5.

The default Settings appearance uses a static landscape strip, native adaptive surfaces and semantic sidebar icons. The earlier palette selection remains available to other panels and the three explicit themes. The host can set LOTUS_OPEN_STUDIO=1 on a windowed launch to open Display once the game is ready. This does not edit the saved fullscreen setting. Command-comma opens the panel during normal use.

## Local verification

Use the private 0.39 translation source folder, the previous signed app, the authorized development keychain and a local reference disk. Keep all private inputs and generated packages out of source control.

```sh
mkdir -p build/prefs
LOTUS_MONICA_PROOF_DIR="$PWD/build/prefs" make -j3 SWIFTC="swiftc -j8" preview-check
python3 -B docs/manual/test_manual.py
sh interface/validation/check_portable.sh "$PWD"
bash qualification/design-studio/stage-app.sh "$PREVIOUS_APP"
app="$PWD/build/Release039/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --manual-reader-test
LOTUS_CHECK=display bash qualification/design-studio/check-app.sh "$app" "$PRIVATE_ADF" "$PWD/build/races"
bash qualification/design-studio/stage-sparkle.sh
bash qualification/design-studio/check-sparkle.sh "$PREVIOUS_ZIP"
```

The staging scripts use fresh directories. Installation tests use disposable copies. Verify the archive in the destination before switching the private Progressive appcast. Preserve the previous feed, keep old archives and check the new feed signature. Sparkle signs the feed and archive. The app itself uses local ad hoc signing.

## Previous 0.37 qualification · 15 December 2026

The optimized preview suite passed with 66 PASS records. Aqua and Dark Aqua captures include a lightness assertion on the working surface. Tests covered ten pages, three legacy themes and the Monica mark. Portable checks and six manual builds passed. The packaged T3 race ran 3128 PAL fields and 3600 forced NTSC fields, with zero reported errors and drops. PCM digests were 551daf8fcc904c53 and 683a5d13a90656c9 respectively.

Sparkle found 37 and installed it on quit from disposable copies of both 0.33 and 0.36.1. The updated executables and manuals matched staging. No physical controller test or notarization was performed. Existing AVFoundation deprecation warnings remain.

## 0.38 preference groups

Display uses six cards. CRT, playback, input, setup, processor, enhancements and updates also group related controls. The dashboard and archive keep their existing layouts. The embedded Paula editor remains a direct child to preserve its lifecycle. The two native appearance checks assert six non-overlapping Display cards and inspect the background lightness. All 66 preview PASS records and six offline manuals were verified. A disposable 0.37 copy found build 38 and installed it on quit. The executable and manuals matched staging after strict signature verification.

The 0.38 T3 race checks matched the previous PCM digests across 3128 PAL and 3600 forced NTSC fields with zero reported errors and drops.

## 0.39 Settings

Use the shared language for the toolbar gear and the app menu. Commands end in an ellipsis. Titles omit it. Command-comma and the existing action remain unchanged. The settings panel updates the host on language changes. Restoring a backup also refreshes both commands. The offline reader uses its own language selection.

The optimized preview suite produced 67 PASS records, including English to Portuguese and back with window, header and callback assertions. Six manuals passed the offline reader checks. Sparkle installed build 39 on a disposable copy of 38. The staged executable and manuals matched after installation.

Build 39 completed the T3 PAL and forced NTSC race checks with zero reported errors and drops, matching the prior PCM digests.

## Accessibility refinement after 0.39

This isolated source checkpoint keeps build 39 as the last installed Progressive update. The gear's VoiceOver label and tooltip, app menu and in-window shortcut hint now use the same localized Settings title. An explicit seven-language shared AppKit test covers these labels and leaves the Command-comma shortcut unchanged. This branch is not a new feed release; staging and Sparkle remain at 0.39.

### Verified shared source revision

- AmigaRecompKit branch `interface/design-studio-a11y`, commit `231d58b2c8a5fd1387c11828e34f3b8389695e20`.
- `InterfaceDesignStudio.swift` SHA-256: `1be0be88cac6a005018b8b88beb3a195165542e052967fa0ee049d9050cc1357`.
- Build with `DESIGN_STUDIO_SOURCE` set to that exact shared file. Do not silently substitute the 0.39 release's earlier dependency. The a11y candidate is source-only and has no new Sparkle feed entry.
- The full `preview-check` passed with a separate BUILD directory, including native Settings window, input, display, PCM and backup qualifications. An AppKit test checked all seven Settings names, tooltips, VoiceOver labels and the unchanged Command-comma shortcut. Six complete manual sources were validated in a separate private qualification folder.
- Physical controller interaction, actual spoken VoiceOver output and a human interface review were not qualified. The installed 0.39 app remains unchanged.

## DS02 — Searchable Settings candidate (16 December 2026)

This is a new isolated source candidate based on the verified 0.39/a11y
checkpoint. The installed 0.39 app, signed Sparkle feed and older builds
are unchanged. The shared Foundation-only search index lives in
AmigaRecompKit interface/design-studio-ds02. Its route IDs, titles,
descriptions and bounded alias lists are supplied by the Lotus 2 host; the
search module never executes or persists settings.

The settings window now includes a native search field between the page
description and the working area. Searches filter the ten sidebar buttons,
show a result count or an accessible empty state, tolerate accents and case,
and leave the current page unchanged until a matching route is selected.
Clearing a query restores all ten pages. Controller page navigation respects
the filtered route IDs and never changes engine timing. The classic sidebar
controls, ten-page shortcuts, Color/CRT layout, app appearance and pause
ownership remain untouched. English is canonical in GitHub; full translations
are private and hash-revision-bound in the qualification build.

Before any release, review the DS02 screenshot at 960 x 680 in Aqua and
Dark Aqua, confirm genuine VoiceOver output and a physical controller, then
reconcile concurrent mainline updates. The current development does not
publish a new Sparkle version or replace the installed application.

## DS02 — Native card contrast checkpoint (16 December 2026)

This branch applies the shared section surface, adaptive canvas, title and
secondary text to the actual Settings window. It retains the existing controls,
routes, and three explicit legacy themes. The OS Increase Contrast preference
selects a thicker outline and unified text ink in the shared adapter; switching
that preference while the window is open is not yet qualified. Selected sidebar
buttons and interactive Studio cards retain their existing implementation.

The exact shared source pin is AmigaRecompKit
`interface/design-studio-ds02-appkit`, commit
`c2138014752a8a2b2a1bb96fae3450cb2daad0a5`.
Build with DESIGN_STUDIO_SOURCE pointing at InterfaceDesignStudio.swift in
that checkout; the search and palette/adapter source files are resolved
beside it. Retain the prior ARK, NEO68K C14, NC13, Musashi and Sparkle 2.10.1
pins. Re-run the existing `make preview-check` with these inputs and a fresh
BUILD directory; optional LOTUS_MONICA_PROOF_DIR records synthetic Settings
window images, not game screenshots.

On Apple M1 Pro, the full preview-check finished with exit 0 on 2026-12-16.
Search, ten-page Settings and input routing, IE17, backup, quick settings,
Metal, offline audio, update checks and HID fixtures passed. Aqua and Dark
Aqua synthetic window renders were produced; no human visual review, real
system contrast toggle, physical controller or spoken VoiceOver test was
performed. The existing source-only search changes were carried from an
uncommitted isolated DS02 worktree, leaving that original untouched.
No app installation, update feed or engine promotion occurred.

## DS02 — Adaptive navigation cards (16 December 2026)

The ten sidebar route buttons now opt in to shared native DS02 drawing
only in Design Studio Auto. Native button actions, keyboard equivalents,
accessibility labels and search routing are preserved. Selected, pressed
and disabled appearances use the shared palette; selection remains a
native button state. The explicit legacy themes retain their prior chrome.
The shared source pin is AmigaRecompKit
`interface/design-studio-ds02-navigation`,
`fa1a1ccc1523689d0bc40d45e422781117e982ed`.
The existing Apple Silicon preview-check passed, including a new assertion
for exclusive selection, opt-in and accessible labels. Synthetic navigation
renders are not a physical controller, spoken VoiceOver, live system
contrast or human visual review. A stronger shape cue in high contrast
and Big Picture remain future work. No Sparkle publication or installation.

## DS02 — Selection shape and contrast redraw (16 December 2026)

Auto-theme sidebar cards use the shared selection underline and attached
button contrast-notification redraw from AmigaRecompKit branch
`interface/design-studio-ds02-selection-cue`, exact commit
`44b5db0f045a6527b10950f11bb7edb9d2dd67f8`.
The configuration fixture checks eligibility for the selected route only,
while retaining all ten routes, accessible labels and search behavior.
Full Apple Silicon preview-check in a fresh build directory (C14, NC13,
ARK/Paula IE17, Musashi and Sparkle 2.10.1 inputs retained) passed with
69 PASS records and exit zero. The shared tests additionally cover
24 palette/shape renders and four native button samples.
No live system contrast toggle, spoken VoiceOver, keyboard-focus
qualification, physical controller or human visual review was performed.
Big Picture is pending; no installation or update publication.

## DS02 — Keyboard focus navigation (16 December 2026)

The Auto-theme sidebar accepts unmodified Up/Down only while an adaptive
navigation button is first responder. Focus moves in displayed route
order, skipping hidden and disabled buttons; page selection and native
Space/action remain separate. Modified shortcuts and other controls
retain native handling. At a boundary or failed focus transfer, native
AppKit handling resumes. No guest or persisted settings are modified.

Shared source pin: AmigaRecompKit branch
`interface/design-studio-ds02-keyboard`,
`c02c8f232f7829902d6b194af705ce398dc6cf4d`.
The Apple Silicon preview-check passed with 70 PASS records, exit zero,
using the existing C14, NC13, IE17/Paula, Musashi and Sparkle 2.10.1
inputs. The initial fixture incorrectly assumed numeric page IDs were
in display order; the corrected test uses the actual sidebar order
(5, 1, 2). It verifies a synthetic native key event, first responder
transfer, hidden/disabled route skipping, boundaries, search isolation
and unchanged configuration/selection. Physical keyboard/controller,
spoken VoiceOver, visual focus inspection and Big Picture remain
unqualified. No installation, stable update or engine promotion.

## DS02 — Independent keyboard focus cue (16 December 2026)

The Auto-theme sidebar inherits the shared top-edge focus segments from
AmigaRecompKit branch `interface/design-studio-ds02-focus-cue`, exact
commit `cca8cfe15fe131a595f524905af1448b4f8e5326`. The selection
underline remains separate; legacy themes and native focus rings are
unchanged. The configuration fixture checks first-responder cue eligibility
across arrow navigation, selected route preservation and transfer to search,
with the cue gated by the window's actual key status.
Full Apple Silicon preview-check in a fresh build directory (C14, NC13,
ARK/Paula IE17, Musashi and Sparkle 2.10.1 inputs retained) finished with
exit 0 and 71 PASS records. Shared tests pass 48 synthetic focus renders
and 16 eligibility combinations. No physical input, spoken VoiceOver,
actual key-window activation transition, live OS contrast toggle or human
visual review was performed. Big Picture remains pending.

## DS02 — Large navigation candidate (16 December 2026)

Play > Interface & setup now offers Large navigation (TV) in the Auto
appearance. The host-only preference defaults to off; explicitly chosen
legacy themes remain compact. At content sizes of at least 850 x 680,
sidebar cards grow to 36 points (15-point labels); at 850 x 760 they
reach 44 points (16-point labels). Smaller windows return to 28/13.
Resizing changes constraints and fonts in place, without rebuilding the
sidebar, choosing a route, or changing the guest configuration. Search
aliases include Big Picture, TV-oriented wording and Portuguese televisão;
filtering does not shrink the targets. This is not a full Big Picture mode.

Shared source pin: AmigaRecompKit branch
`interface/design-studio-ds02-large-navigation`, commit
`426db7fbfed54b1afc6f04910a8d1a769bf01b68`.
`InterfaceDesignCardAppKit.swift` SHA-256:
`6cded4c859c2a1ab674fda9b1f2d970dd4e277dfbcbe7328813d96c3a895f4de`.
Full native ARM64 preview-check completed in a separate build directory
with C14, NC13, IE17/Paula, Musashi and Sparkle 2.10.1: exit 0, 72 PASS
records, including resize/search/route/configuration isolation. The
shared AppKit geometry test passed 112 combinations and two invalid
sizes plus preceding appearance and focus tests. Manual release content
and private translations remain unchanged. Actual TV viewing, full-screen
Big Picture controls, physical controller use, spoken VoiceOver, and
human visual review remain unqualified. No installation or feed change.
