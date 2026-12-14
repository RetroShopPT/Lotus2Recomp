# Shared Original media lifecycle — INT-08 collection qualification

14 December 2026. Base collection commit `72d461a1cb6dbcba83d6c28cdb1a1967eead36ba` (INT-07). Shared AmigaRecompKit source pin `db3ee9de741af4ee4bc0d48bc9bf5383ff35a7ec`. The build verifies the exact Session Engine, Original media consumer and Display D7 source files against that pin. The reference worker remains Musashi-based, using `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.

## Actual media ownership

Each collection session owns one optional shared Original media consumer. The diagnostic window enables it. The serialized owner validates a STEP packet and its captured generation before submitting the raster and PCM. The existing Display Engine D7 SDR zero-effect pass runs on real Metal textures; the consumer converts RGBA to BGRA and checks the GPU readback against every original byte. At most three immutable texture pairs are outstanding. The UI displays the last completed readback using its existing NSImage view, not a Metal drawable or live scanout.

Original signed 16-bit stereo PCM is converted exactly to normalized Float32. A native AVAudioSourceNode and AVAudioEngine manual offline graph consume fixed 512-frame blocks. The last partial block is padded only at normal shutdown; the padding is separately counted and never counted as guest PCM. A failed operation blocks the session and requires explicit recovery. No system default route, physical audio output or volume is changed. The locked source feed is offline-only, not a real-time audio callback implementation.

After the worker is stopped and input/producer barriers are acknowledged, the supervisor checks the independent audio and video drains before acknowledging their native Session Engine barriers. Normal audio drain requires all accepted guest frames rendered; normal video drain requires all submitted GPU commands completed and verified. Failed resources remain owned until explicit recovery confirms quiescence. No prior guest command or output is replayed. A new session gets a new media consumer and its own generation.

## Reproduce

```sh
sh trilogy/collection/check-ark.sh /path/to/AmigaRecompKit \
  /path/to/musashi /private/authorized-reference.adf \
  /path/to/existing/private/Manuals
```

The existing native package builder takes the same `--ark-source` pin. The app is a local development qualification candidate; no installation, distribution, new update identity or game resource is included. The seven existing manual editions (0.1.2) are unchanged; this document supplements the developer instructions.

## Validation

M1 Pro / arm64, macOS 27.3. Four actual reference worker sessions alternated PAL/NTSC twice, 160 eight-field requests per session with scripted digital inputs on both ports. Returned packet and counter traces matched within each mode. Every submitted GPU image was checked byte-for-byte, and all guest stereo PCM was rendered and compared sample-for-sample.

| Mode | Sessions | Guest fields per session | Completed GPU images per session | Guest PCM frames per session | Offline padding per session |
| --- | ---: | ---: | ---: | ---: | ---: |
| PAL | 2 | 1280 | 109 | 1226827 | 437 |
| NTSC | 2 | 1280 | 100 | 1023071 | 417 |
| Total | 4 | 5120 across sessions | 418 across sessions | 4499796 across sessions | 1708 across sessions |

All four retired consumers had zero pending GPU commands, peak in-flight count 1, equal accepted/rendered PCM counts and maximum normalized sample error 0.0. All closes passed. No raw image or sound payload was stored. The kit's independent synthetic media fixture also tests variable packet sizes, four new graphs, bounded asynchronous GPU submissions, final partial-block drain and closed-session rejection.

The isolated app compiled, was ad-hoc signed, and strict deep signature verification passed. Existing synthetic protocol/timeout/recovery and collection-window tests and all seven offline manual render/search/preference/fallback tests passed. The package self-test uses synthetic fixtures; the real worker/media tests were performed separately against the same source. Existing Apple SDK deprecation and linker alignment warnings remain.

## Remaining

Physical playback, continuous drawable presentation, actual real-time pacing and independent GPU/audio completion under live output have not been qualified. There is no physical controller or force-feedback device in this diagnostic path. Lotus I/III are not yet qualified. Cross-title switching, full save states and real R21 game execution remain separate gates. Do not equate exact offline PCM and offscreen raster readback with physical playback or scanout.
