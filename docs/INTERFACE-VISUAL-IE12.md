# IE12 — adaptive menu and visual recovery integration

14 December 2026. Development qualification of the existing Lotus 0.27 application. No release or installation.

## Sources and scope

- Lotus IE11 Visual Studio: `a8b929abe056f7ffaeee7806e40e8db0f42d43f3`, based on the published Fusion INT-05.
- AmigaRecompKit IE12: `beffb9dd39a9e358ecddec8a1fb5ff1c72ac48b4`, exact shared source pin. The shared menu, language and localized panel sources are reused without modification. Hardware, runtime, native and audio files are unchanged from IE11.

The Play page now offers Shared UI language and the adaptive menu launcher. The ten existing Studio routes are represented by stable page IDs. Their titles and common Visual Studio controls support English, Portuguese (Portugal), Spanish, French, Italian, German and Japanese. The host-specific descriptions, existing sidebar and legacy controls remain English. Search uses the chosen locale; the manual language is independent and six complete offline manuals are bundled privately.

The modal launcher shares the directional graph for opt-in controller input, keyboard and mouse. The AppKit window forwards only focused normalized keyboard events and does not install an event monitor. Repeated confirm/back events are suppressed in the focused launcher. Requests carry the exact snapshot and page scope, must match the captured host configuration, and are consumed once. The existing Studio owns pause and input return; closing the launcher routes only to an existing page, not an engine command. Visual Studio retains IE11 draft, favorite and profile behavior. The full game and UI language are not translated by this change.

## Recovery schema 2

The existing settings envelope (format 1, integrity SHA-256) remains unchanged. The Lotus settings payload schema 2 includes validated visual-library data and the shared interface-language ID. Schema 1 restores the older settings without touching either newer preference. Schema 2 requires both fields and validates the bounded library and language before writing any preferences. Unsupported future or malformed payloads are rejected. A corrupt current library blocks capture and therefore the required pre-restore safety backup; it is not silently discarded or overwritten. The existing pre-restore confirmation, private verified backup and paused host behavior remain. The sequential UserDefaults writes are not a guaranteed atomic filesystem transaction. Neither schema captures a race save state or imported game data.

Preferences, bundle ID and settings-backup folder are isolated to the IE12 candidate. The original IE09 publication remains pending; IE08 dashboard actions and unrelated active Trilogy work were not merged. The canonical English manual and private PT-PT/ES/FR/IT/DE editions now describe the menu and schema 2. UI localization source is compiled into the app; the five translated manual sources are kept private.

## Observed qualification

Apple M1 Pro, macOS 27.3. Linked native ARM64 Hybrid build, Musashi 313ebf1, private 8725-site AOT profile. Native preview-hybrid-check passed twice, including IE11 real catalogs and visual transaction tests, IE12 route/localization tests for seven languages, stale and repeated action rejection, schema 2 round-trip, schema 1 preservation of a nonempty newer visual library, malformed/future schema rejection and corrupt-store protection. F1, Studio, D9, offline PCM, input/HID and updater-policy regressions passed. The native modal integration compiled; manual keyboard/controller interaction and actual layout were not inspected.

English generator regression and six-language catalogue generation passed. Private app signed ad hoc and checked for absence of bundled ADF. Native WebKit load, search and zoom/reset passed 6/6 (13 chapters each).

Four accelerated races ran on the same linked private app. Legacy and shared Original audio matched the PCM hash and guest counters for both modes:

| Timing | Fields | Valid | PCM frames | Errors | Drops | PCM FNV-1a |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| PAL | 3128 | 2008 | 2998058 | 0 | 0 | 1d55728b099dbb93 |
| NTSC Force | 3600 | 2266 | 2877389 | 0 | 0 | 9de910c35001987b |

Shared bridge drained and detached. Scripted races did not exercise the modal menu during play. Physical controls, manual layout, linguistic review, sustained 120 Hz, HDR, enhanced audio, real Trilogy switching, save states/trainers and iPadOS remain unqualified. Existing SDK warnings remain. No release, no replacement of the installed app.

Next: reconcile the active Trilogy adapter and published engine checkpoints, validate actual modal keyboard/controller operation, extend localization to game-specific text, and consider a portable recovery contract for multi-game visual libraries.
