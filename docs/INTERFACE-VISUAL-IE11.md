# IE11 Visual Studio — Lotus II integration checkpoint

14 December 2026. Development candidate of the existing 0.27 application, not a release. This is a separate qualification worktree from the pending IE09 checkpoint.

## Source and ownership

- Published Fusion INT-05 base: `83e2582ff8018a329e50fce41ad5ef22eb95fb01`.
- Shared Interface Engine IE11: `bf23567da2fd191a8db8edcc151bc3ca5d540398`. The shared InterfaceEngine, InterfaceHostSession, InterfaceVisualStudio, InterfaceVisualLibrary, InterfaceVisualPanel and InterfaceVisualProfilesPanel source files are copied verbatim. The ARK build is pinned to IE11; its hardware/runtime/native/audio implementation is unchanged from the previously qualified INT-04 code pin (runtime documentation differs).
- The old IE09 local worktree and active IE12/Trilogy worktrees are untouched. This targeted integration does not include IE08's seven dashboard action buttons or the unpublished IE09 application changes. Reconcile with those checkpoints before promotion.

The CRT Studio adds a native modal Visual Studio with three real catalogs (14 masks, four picture presets, six filters) and a Profiles mode. A/B displays static mask swatches produced by the existing Display Engine; no live renderer comparison and no generated picture/filter previews. Search, favorites and named three-selection profiles reuse the IE11 components. Apply validates the exact host configuration and draft scope, sends one configuration to the game and reads back the result. Cancel/Done discard unapplied edits. Dirty drafts block switching catalogs. The paused Studio owns the sheet lifetime; its scope is invalidated on close. The existing game host retains pause, input, display and preferences ownership.

The visual library uses a new versioned UserDefaults data key in the candidate's isolated preferences. Corrupt or incompatible stored data are not overwritten. Favorites and named selection profiles are separate from the existing complete CRT profiles and settings backup format; no automatic migration or cloud sync. Only the three explicit appearance selections change on recall. No new shader, guest hardware, CPU, timing, audio or input protocol code.

The canonical English manual and private PT-PT, ES, FR, IT and DE editions describe the new workflow. The packaged app uses the IE11 Visual identity and separate settings backup folder. No game data or translated sources are committed to GitHub.

## Qualification

Apple M1 Pro, macOS 27.3. Linked ARM64 build; Musashi 313ebf1, private 8725-site AOT profile. Native `make preview-hybrid-check` passed twice after the pin was updated. Real catalog and mapping test covered 14/4/6 options, preference isolation, profile recall and corrupt library refusal. Native sheet-model tests with synthetic host closures passed: static mask preview, draft and stale-action rejection, favorites, multi-catalog profile recall, scope invalidation and authoritative readback. The real host sheet is compiled and connected; no manual visual review or physical controller interaction is claimed. Existing Studio, F1, settings backup, Metal D9, offline PCM, input and update-policy gates passed.

English generator regression and six-language catalogue generation passed. Private app signed ad hoc and checked for absence of bundled ADF. Native WebKit manual load/search/zoom/reset passed in all six languages (13 chapters each).

Four accelerated races ran on the same linked private app. Legacy and shared Original audio matched the PCM hash and guest counters for both modes:

| Timing | Fields | Valid | PCM frames | Errors | Drops | PCM FNV-1a |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| PAL | 3128 | 2008 | 2998058 | 0 | 0 | 1d55728b099dbb93 |
| NTSC Force | 3600 | 2266 | 2877389 | 0 | 0 | 9de910c35001987b |

The shared bridge drained and detached. These scripted races do not exercise manual Visual Studio interactions during live gameplay. Physical audio, controllers, sustained 120 Hz, HDR, manual visual review, iPadOS, localized UI and complete multi-game switching remain unqualified. The older SDK warnings remain. No release or installation.

Next: merge the pending IE09 and latest IE12 work when authorized and qualified, include the visual library in a versioned recovery plan, verify manual interaction, and reuse the visual adapter contract in Trilogy.
