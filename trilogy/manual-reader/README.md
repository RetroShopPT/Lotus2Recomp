# Embedded User Manual

Edition 0.1.1 — MG-02 development application.

## Documentation policy

GitHub is English-only: the canonical user and developer manual is
[MANUAL.md](../MANUAL.md), and technical documentation, README files,
validation records and changelogs are written in English. Complete localized
editions are maintained in a private, versioned resource directory outside
the repository. Do not commit translations, private paths, application
bundles or original game content. Preserve normal Git history.

Every program development milestone updates the canonical English manual
and its validation record. Before packaging a multilingual build, update
all localized editions to the same manual version. A localized edition must
contain every chapter and the unchanged technical examples. The packaging
gate checks structure and version, not human translation quality.

## Build and test

On an Apple Silicon Mac with Xcode Command Line Tools and Python 3:

```sh
python3 trilogy/manual-reader/package.py \
  --localizations /path/to/private/manuals/0.1.1 \
  --output 'build/Ultimate Lotus Trilogy - Development 0.1.1.app'
```

The private directory supplies pt-PT.md, es.md, fr.md, de.md, it.md and ja.md.
English is always copied directly from the repository's MANUAL.md. The
first lines identify edition and locale, followed by the same title and
eight ordered numbered chapters. The two fenced technical examples must
match English exactly. The script checks bounded UTF-8 files, writes a
SHA-256 manifest, builds the Swift/AppKit app, signs it locally, verifies
the signature, runs self-tests and moves the validated app to a new path.
It will not overwrite a previous application. No network request is made
by the reader; use a locally available private translation directory.

Open the app and use Help > User Manual. The help window provides a
language selector, chapter navigation, native selectable text, search
and a separately saved language preference. The initial language follows
the system preference when supported; Portuguese selects pt-PT. A missing
or invalid translation falls back to the bundled English edition. If
English is also unavailable, the reader reports the error.

## Integration boundary

ManualReader.swift contains the reusable library, document renderer and
window controller. The collection host can retain a ManualWindowController
and invoke showManual() from its Help menu. main.swift supplies the
development application's menu and launch path; it is not the eventual
game host. Keep help resources in Contents/Resources/Manuals.

The development app is a manual reader, not a playable Trilogy release.
It does not include the existing diagnostic worker or any original
game data. MG-02 game execution remains independently validated using
the worker in this branch. Game selection, real title switching, Metal,
audio, input, saves, Sparkle and all playable collection UI remain separate
integration milestones. Local ad-hoc signing is not notarization or public
release qualification.

## Qualification

Apple M1 Pro, arm64, native Swift/AppKit build: all seven editions passed
eight-chapter parsing, rendering, searching, language preference storage
and missing/invalid/unsupported-locale fallback checks. Technical code
examples match the canonical English edition. Strict deep code-signature
verification passed. All seven editions are bundled. These are structural
and programmatic GUI-component tests; no independent native-speaker review,
manual visual review of all languages or full gameplay was performed.

See [MG-02 validation](../VALIDATION.md) for the separate guest-worker
results. Do not conflate manual qualification with game compatibility.
