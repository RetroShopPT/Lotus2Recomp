# IE13 — title-scoped collection interface

14 December 2026. MG-03A + IE13, development version 0.1.3. No stable release.

## Source and boundaries

- Base collection commit `2565c92f67a4ace781ff46521d36a49c454a8ad6`.
- Shared Interface Engine source pin `06fbcb0d225a36bd5e72a0e0a6ddc1413c792f5e` ([IE13](https://github.com/RetroShopPT/AmigaRecompKit/tree/integration/interface-engine-ie13)).
- The existing settings envelope inspector is reused byte-for-byte from Lotus IE12 `a4e209de50d9e17c73c89b7ee8a005599050e635`.
- Existing worker, supervisor, generation gate and guest data validation are unchanged.

The adaptive catalog uses the shared IE12 menu and locale model. All three cards are inspectable; Lotus I and III remain unavailable for execution. The card only selects the title, never launches or switches a guest. Keyboard events are handled only by the focused catalog window. Shared menu labels support seven languages; existing descriptive text and legacy controls remain English. Controller input for this catalog is not wired. The tools require an idle, unblocked collection; no active guest is modified.

The visual library maps Lotus I/II/III to stable IDs ultimate-lotus-1/2/3. Each has a separate validated UserDefaults key inside the isolated qualification app. The import/export UI displays stored favorite and profile counts and a bounded list of profile names. Export writes a new .arkvisual file, refusing to overwrite an existing file; the archive is checked after writing. Import validates the expected title and exact captured store bytes and requires explicit replacement confirmation. Missing or corrupt data are not silently replaced. The version-1 visual archive is structurally validated, not authenticated or encrypted. UserDefaults is not a crash-atomic filesystem or multi-process transaction.

For Lotus II only, a version-2 Lotus settings payload (.lotusbackup) can be inspected with its existing integrity envelope. Only the bounded visual library is decoded and imported; all other settings are ignored. Schema 1 and wrong-title backups are rejected. The diagnostic renderer does not apply the stored masks, presets or profiles; this is storage and transfer preparation, not a Display Engine integration. No race state, game media or private fixture is distributed.

## Qualification

Apple M1 Pro, macOS 27.3. Native arm64 app with a separately bundled Musashi reference worker (313ebf1). The shared kit IE05–IE13 interface suite and native AppKit/SwiftUI checks passed. The signed local Trilogy 0.1.3 package passed seven complete manuals (eight chapters each), localization/search/fallback, existing subprocess and generation regressions, blocked shutdown, native window initialization, and new catalog route tests in all seven languages. Visual archive round-trip, no-overwrite export, Lotus II schema-2 extraction, schema-1 rejection, wrong-title isolation, stale and corrupt-store protection passed using synthetic fixtures.

The lawful private reference ADF was available again. The packaged reference worker repeated two independent PAL traces of 160 requests (eight fields each). Both ended at 1280 fields, 17377759 CPU steps, 181309440 modeled cycles, 109 valid image batches, 1226827 PCM frames drained; SHA-256 a00d9e8ea4ac8c9ec322cf243cb64c10b328630bc1cb506e93730b4b5a817926 matched the prior MG-02 result. This is same-backend restart reproducibility, not a real inter-title switch, an independent hardware reference or a native CPU benchmark. No live playback, physical controllers, full race, manual visual/linguistic inspection or iPadOS qualification.

The English manual is canonical. Six complete translations remain private build inputs and are bundled with English. The app is ad hoc signed, isolated under the IE13 qualification identity, with no updater or bundled original assets. Existing stable app, IE12 Lotus and MG-03A branches are untouched.

Next: connect title-scoped preferences to actual qualified renderers, provide an editing path where catalogs are real, qualify collection navigation physically, and integrate the next real title adapter. Do not mark an unimplemented renderer or game as available.
