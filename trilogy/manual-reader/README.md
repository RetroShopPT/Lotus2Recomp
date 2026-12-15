# Collection host and embedded user manual

Edition 0.1.11 — IE16, Copper pause and MG-03D Live Stereo.

## Documentation policy

GitHub is English-only. The canonical user and developer manual is
[MANUAL.md](../MANUAL.md); technical documentation, README files,
validation records and changelogs are written in English. Complete localized
editions are maintained in a private versioned resource directory outside
the repository. Do not commit translations, private paths, application
bundles or original game content. Preserve normal Git history.

Every program development milestone updates the canonical English manual
and its validation record. Before packaging a multilingual build, update
all localized editions to the same manual version. A localized edition must
contain every chapter and unchanged technical examples. The packaging
gate checks structure and version, not independent linguistic quality.

## Build and test

On an Apple Silicon Mac with Xcode Command Line Tools, Python 3 and
prebuilt Musashi at revision 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd,
use AmigaRecompKit revision cb2ac46ffb338be8f88ef28038aa259451136512.
The package, reference checks and silent probe use the same [pin](../collection/ARK_REVISION). The checker rejects a mismatched HEAD or changes to the shared inputs. The app records the commit as AmigaRecompKitRevision in Info.plist. The following command creates a new local app.

```sh
python3 trilogy/manual-reader/package.py \
  --localizations /path/to/private/manuals/0.1.11-DS01 \
  --ark-source /path/to/AmigaRecompKit \
  --musashi /path/to/musashi \
  --output 'build/Ultimate Lotus Trilogy - 0.1.11 Design Studio.app'
```

The private directory supplies pt-PT.md, es.md, fr.md, de.md, it.md and ja.md.
English is always copied from the repository's MANUAL.md. The first lines
identify edition and locale, followed by the same title and eight numbered
chapters. The two fenced technical examples must match English exactly.
Each chapter needs body text. The usage and troubleshooting chapters
must name the Live Stereo control so every edition covers the option.
The live instructions also describe the Host sample of 50 intervals, its 30 ms
threshold, Images count and the separate Gaps audio counter. The package checks these terms.
The script checks bounded UTF-8 files, writes a SHA-256 manifest, builds
the Swift/AppKit collection and reference worker, signs the local app,
verifies the signature and runs self-tests before publishing a new local
path. It will not overwrite a previous application. The synthetic protocol
fixture is used only during the test and is not included in the bundle.

## Using the development application

The three-title catalog enables only the Lotus II reference adapter.
Choose a lawful supported ADF, then Start Reference Session. The supervisor
validates exact size/hash, prepares a private read-only temporary copy
before stopping the active guest and starts one worker. Advance 8 Fields
or Run Boot Probe shows the last valid diagnostic raster and drained PCM
counts. Run Live Preview schedules single PAL field requests, nominally
50/s, with no accumulated requests after a stall. Port 1 uses the arrows
and Space. Port 2 uses WASD and F at their physical key positions.
Escape, Pause, focus loss and Help pause the preview, release the keys
and discard pending audio. Press Escape again once the request completes
to resume. Stop Session ends the child and unlocks title selection.
A failed shutdown blocks replacement. Collection > Show Collection returns
to the catalog.

To use the original stereo mix, enable Live Stereo in an active session
before starting or resuming live preview. Untick to mute during playback.
Audio is off in every new session. Diagnostics are silent. Help > Live Stereo
opens the matching passage in the selected manual language. If the default
output changes, pause, check the device, enable stereo again and resume.
See [audio integration and test instructions](../collection/LIVE-STEREO.md).

Choose Gamepads + Keys after starting a session and before running the
preview. Leave up to two extended gamepads at rest until their port labels
appear. Gamepads swapped exchanges the pad assignments. The keys stay
on the same ports. Help > Gamepads opens the instructions in chapter 3.
When the Copper panel shows ESC, press Escape again to resume. For the
larger layout, set TRILOGY_BIG_PICTURE=1 when running the native test.
See [controller and output tests](../collection/LIVE-GAMEPADS.md).

Help > User Manual opens the integrated window. It provides language
selection, chapter navigation, native selectable text, search and a saved
language preference independent of game settings. The initial language
follows the system preference when supported; Portuguese selects pt-PT.
An absent/invalid translation falls back to English; if English is also
unavailable, the reader reports the error. The help is entirely offline.

## Integration boundary

ManualReader.swift contains the reusable library, document renderer and
window controller. The collection host retains the manual controller.
CollectionRuntime.swift owns the fixed catalog, resource preflight,
bounded private worker protocol and generation-tagged supervisor.
CollectionWindow.swift supplies the AppKit collection and diagnostic UI.
The worker uses Musashi, not a fully native game CPU. There is no
automatic resource acquisition or arbitrary adapter loading.

This is a local ad-hoc-signed development app, not a playable or
notarized Trilogy release. Lotus I and III remain unavailable.
Sustained Metal pacing, listening and physical controller tests, inter-title switching,
save states and Sparkle remain separate integration milestones. The
existing Lotus II application and update feed stay untouched.

## Qualification

Apple M1 Pro, arm64, native Swift/AppKit build: all seven editions passed
eight-chapter parsing, rendering, searching, language preference storage
and missing/invalid/unsupported locale fallback. Technical code examples
match canonical English. Deep strict code-signature verification passed.
Native collection initial controls and image conversion were tested.
Real subprocess fixtures qualified switching, preflight preservation,
stale generations, malformed and truncated responses, timeouts and
shutdown failure/recovery. The actual bundled Lotus II worker rejected
synthetic invalid media. The exact authorized reference was recovered. Native qualification reran
four actual PAL/NTSC sessions and exercised the live AppKit timer, pause,
resume and clean stop through field 1400. Actual inter-title switching
and manual physical play remain unqualified.
No independent native-speaker review or manual visual audit of all
languages was performed. See [validation](../VALIDATION.md) and
[reference research](../collection/REFERENCE-RESEARCH.md).

## INT-07 build supplement

The collection package now links the qualified Session Engine source. Supply `--ark-source /path/to/AmigaRecompKit` to `package.py`; see [shared native collection qualification](../collection/ARK-INT07.md). The original INT-07 record describes edition 0.1.2.

Use the current kit pin above and the 0.1.9 private manual directory for
the native test. The complete command is in [LIVE-STEREO.md](../collection/LIVE-STEREO.md).

### IE13 collection tools

The package includes the pinned shared IE13 interface source, adaptive three-title catalog, seven shared UI languages and independently scoped visual libraries. The visual-only .arkvisual archive can be imported/exported while the reference session is stopped; Lotus II accepts the validated visual field from an IE12 schema-2 .lotusbackup. The diagnostic worker does not render these settings. See [integration and validation](../collection/INTERFACE-IE13.md).

### IE14

The 0.1.4 qualification package reconciles the D12 collection and IE13 recovery tools with the pinned IE14 adaptive Big Picture and Visual Remote components. The Visual Studio applies compatible settings only at the paused, drained Metal boundary in Lotus II. See [IE14](../collection/INTERFACE-IE14.md).

## Pause overlay build supplement

The collection links the shared Copper overlay. Press Escape to pause. Wait for the on-screen ESC key before pressing Escape again. The collection test supports TRILOGY_BIG_PICTURE=1. See [pause overlay qualification](../collection/PAUSE-OVERLAY.md).

## IE16 and MG-03D

The visual studio uses the shared profile editor and keyboard, checked against the current paused display and saved library. The new development identifier keeps preferences isolated. Use visual export and import to transfer profiles. Edition 0.1.9 covers the profile controls and pause panel in all seven manuals. See [integration and test coverage](../collection/INTERFACE-IE16.md) and [IE15 background](../collection/IE15-STEREO.md).


## Integrated host 0.1.9

The app links the shared session, stereo transport, controller routing, Copper overlay, visual editor components and 18-choice mask library directly from INT-10. The D12 Metal presenter uses the extra D14 masks. The standalone D14 calibration window, Dev 12 monitor, IE17 setup wizard, RC7 spatial studio, NC-03 and T3 research targets remain kit components. The reference worker continues to use Musashi. The independent bundle identifier keeps development preferences separate. Transfer visual profiles with the existing export and import commands.

Use the [gamepad and native test instructions](../collection/LIVE-GAMEPADS.md) for both presentations. Retain the private originals, editions and compiled app outside Git.

### Compare field timing

Use the single kit checkout above. Set MANUALS to a folder containing all seven current editions, including the English file. Use the same hardware and output route for each comparison. The first command builds the qualification executable and runs Big Picture. The next two commands reuse the same executable for Standard and an optional polling control.

```sh
export TRILOGY_TIMING_FIELDS=500
TRILOGY_IE16_RENDER=1 TRILOGY_BIG_PICTURE=1 sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$ADF" "$MANUALS"
b=build/ark-stereo-qualification
TRILOGY_BIG_PICTURE=0 "$b/collection-qualification" "$MANUALS" "$b/protocol-fixture" "$b/lotus2-worker" "$ADF"
TRILOGY_POLLING=1 TRILOGY_BIG_PICTURE=0 "$b/collection-qualification" "$MANUALS" "$b/protocol-fixture" "$b/lotus2-worker" "$ADF"
```

Timing requests accept 100 to 3,000 fields. The test pauses on the next outstanding request, so the recorded field count may be higher. Request intervals, worker service time and handoff to the main queue are measured independently. See the [separate zero-sample output test](../collection/LIVE-STEREO.md#integrated-deadlines-in-019) for physical output.

## Design Studio DS01 on INT-11 · experimental 0.1.11

The kit pin now selects INT-11. The Live delivery meter, direct packet reads and collection-only COLOR00 renderer are included. The reference CPU remains Musashi; standalone T4.2, NC-05, D16, Dev 13 and IE17.1 studios remain opt-in kit targets. See the [Live notes](../collection/LIVE-019.md).
