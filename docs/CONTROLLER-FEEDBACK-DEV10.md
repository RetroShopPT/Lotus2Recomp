# Controller feedback Dev 10 — IE12 consumer candidate

Base: a4e209de50d9e17c73c89b7ee8a005599050e635 (experimental/fusion-visual-ie12).
Controller Engine source: RetroShopPT/AmigaRecompKit commit 7fbd014fefc0c8905582589ea22d15d079e28699.

The Controls page exposes the reusable native AppKit feedback settings panel with separate P1/P2 preferences, EN and PT-PT labels and explicit unavailable reasons. The consumer declares digitalOnly: only Original/off may be reviewed. No persistence of draft selections, physical device pairing, haptics engine, new GPA packets, wheel torque or guest gameplay changes. No real speed, surface, impact or proportional path has been qualified. The sheet closes with its owning configuration window. No stable branch or release changes.

## Native validation

Apple Silicon, macOS 27.3. make preview-check and build/InteractivePreview --configuration-test completed successfully.
PASS: native Quick Settings overlay layout, draft adjustment, Apply/Cancel and single close callback
PASS: real Lotus IE06 adapter — scoped F1 draft, stale callbacks, readback, preserved guest/input/D9 preferences and capability snapshot
PASS: keyboard map, joystick thresholds, diagonal, Fire and opposite-direction neutralization
PASS: Classic AutoFire naming, v0.20 serialized keys preserved
PASS: LLAPI 3/3 cadence, manual override, independent ports, toggle reset, GPA USB IDs and adapter-owned turbo
PASS: v1 profile migration, separate v2 persistence and older-version rollback
PASS: controller profiles, assignment release guard, primary/alternate, normal/hold/toggle, PAL autofire, neutralization, reconnect and invalid persistence
PASS: GPA status UI, explicit read callback and adapter turbo ownership
PASS: AppKit controller editor, physical-input capture, draft, wizard, skip/cancel, alternate, no-device and save
PASS: Metal presentation on Apple M1 Pro, 307200 BGRA pixels, nearest sampling and letterbox
PASS: NeoGeo scanlines/CRT, 2464000 pixels, 2x/2.5x/3x, 18% beam, 6% mask, 10% vignette, <=1 channel rounding
PASS: classic monitor RGB mask, NeoGeo/classic zero-intensity bypass, 4:3 viewport
PASS: optional Soft Picture edge interpolation, nearest rollback, experimental motion phase and discontinuity reset
PASS: bidirectional tile motion midpoint 48384/48384, exact endpoints, pair cache, scene-cut fallback and reset
PASS: D7 motion 48384/48384 midpoint, exact endpoints, scene cut fallback
PASS: 12 custom masks x three physical pitches, 9216000 GPU pixels, compensation, letterbox, zero strength and no double mask
PASS: D5 OCS pool, 24 changing frames with two source allocations
PASS: D8 imported mask in OCS shader, strength bypass, pooled half bloom and EDR Presenter
PASS: D9 OCS session boundary, black reset, old-generation rejection and fresh frame
PASS: D1 GPU SDR reference, neutral identity, exact texture reuse/sequence preservation, identical motion pair and odd integer viewport
PASS: bounded PCM queue, backpressure, flush and stale callback epochs
PASS: AVAudioEngine offline 4096 stereo frames, 4096 nonzero, channel ratio preserved, max error 0.0
PASS: Bliss-Box pressure parser and guarded finite rumble packet; no physical device required
PASS: Bliss-Box read-only report parser, port and VID/PID checks, short/foreign/bootloader reply rejection
PASS: classic HID signed/unsigned axes, hats (4/8 positions), diagonals, neutral and opposite-direction handling
PASS: real Lotus IE11 catalog (14 masks, four presets, six filters), isolated profile mapping and corrupt store protection
PASS: fourteen procedural mask tiles, neutral RGB averages, swatches, zero strength and pitch policy
PASS: fixed-clock PAL-to-60 resampling, fractional phase, bounded history, stalls, gaps and reset
PASS: measured FPS/field rates, reset and pause
PASS: game settings persistence, defaults, range normalization, invalid data and CPU launch policy
PASS: Game Archive private storage, missing files, format/size guards, exact bytes and separate cover/manual slots
PASS: native archive PDFKit / ImageIO synthetic decode
PASS: native IE12 Studio menu localized routes, one-shot completion, stale host rejection
PASS: native IE11 visual sheet transactions, static previews, canceled/stale drafts, exact profile recall, persistence and host readback
PASS: native IE06 Dashboard all nine host capabilities, unavailable operations, real entry reading
PASS: Dev10 native AppKit feedback panel, PT-PT and EN, unavailable states, P1/P2 intensity, cancel and revision-scoped review
PASS: Lotus Controls page exposes Dev10 capability preview; no game settings or physical output changed
PASS: Interface Studio ten pages, three persisted themes, original control bindings, CRT masks, deferred timing, defaults and close
PASS: Studio native controller focus, page routing, slider target/action and close

The tests use synthetic input and the real native UI bindings. No race, physical actuator, Hybrid executable or packaging test performed. Existing AVAudioEngine deprecation/linker warnings and synthetic PDF decode warning observed.
