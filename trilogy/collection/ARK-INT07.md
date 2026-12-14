# Shared Session Engine — INT-07 collection host qualification

14 December 2026. MG-03A collection source based on `2565c92f67a4ace781ff46521d36a49c454a8ad6`, merged with the INT-06 worker qualification `1791a8f2078549c06d630319d03e0d0ff7e360b3`. Shared Session Engine source pin `9583669936d468c3d2a578cacb071ffdb8a35b2f`; the two session source files are checked against this pin at build time. The consolidated kit code is `048c37c1181db9e43a411226f3ae5d5e7757f919`. Musashi remains pinned to `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.

## Native host integration

The existing AppKit collection window, serial worker queue, immutable private resource preparation and offline manual reader are retained. The Swift collection owner now delegates phase, generation, transition and barrier decisions to the shared C11 Session Engine. Stable native storage and a registered adapter connect the resource/worker lifetime to the same coordinator used by the headless qualification.

A normal transition requires QUIT/BYE, clean child exit, EOF and closed pipes. Failed protocol/drain blocks the session; explicit stop recovery reaps only the owned child. Startup failure is cleaned up or retained as blocked. Preflight failure leaves the active guest untouched. The window passes its captured generation to STEP; stale commands and callbacks are rejected. The collection serial queue consumes each complete worker packet. There is no live GPU or physical audio device in this diagnostic UI: no claims of hardware drain are made.

## Reproduce

```sh
sh trilogy/collection/check-ark.sh /path/to/AmigaRecompKit \
  /path/to/musashi /private/authorized-reference.adf \
  /path/to/existing/private/Manuals
```

Package the local development candidate using the existing seven-edition help inputs:

```sh
python3 trilogy/manual-reader/package.py --ark-source /path/to/AmigaRecompKit \
  --musashi /path/to/musashi --localizations /private/manuals \
  --output /private/Trilogy-Qualification.app
```

This candidate retains the 0.1.2 manual edition; the present document supplements its developer instructions. The private translations are unchanged. No ADF or game asset is packaged, no update identity or installed application is modified.

## Validation

Apple M1 Pro/macOS 27.3. Native host typecheck, synthetic process/handshake/payload/timeout, stale generation and blocked recovery tests passed. Four actual reference worker sessions alternated PAL/NTSC twice, 160 requests of eight fields per session, with both digital ports exercised. Full returned payload/counter trace hashes matched within each mode. PAL: 1280 fields, 109 valid image batches, 1226827 PCM frames. NTSC: 1280 fields, 100 valid image batches, 1023071 PCM frames. Clean final stop passed. Native AppKit raster conversion tested.

The internal local app was built with the shared Session Engine linked, ad-hoc signed, and strict deep signature verification passed. All seven existing eight-chapter manual editions passed render/search/preference and fallback tests. The packaged self-test uses synthetic fixtures; the real worker traces were tested separately. No interactive physical play, full Metal/audio resource drain, cross-title switching, save-state restore or R21 execution of the game has been established.
