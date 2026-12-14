# User manual policy

English is the only canonical manual language in GitHub: [Manual-EN.md](Manual-EN.md).
Keep other translations and generated HTML outside the repository. Do not commit them, even to a development branch. Existing historical revisions remain recoverable without rewriting Git history.

The offline AppKit/WebKit reader loads verified resources from its own app bundle. Chapter links, text search, zoom and language selection work without downloading content. English is included in a source-only build; private application builds supply all five complete translations through the external directory `LOTUS_MANUAL_TRANSLATIONS_DIR`. The current private catalogue contains six languages.

The private directory contains a `translations.json` manifest with the English source SHA-256, each locale label and localized index/footer, and each translated source SHA-256. The packager rejects missing locales, changed English revisions, incomplete chapters and mismatched translations. Update all translations and review their content before regenerating this manifest for a new release. These checks ensure structural completeness and revision consistency, not a substitute for human linguistic review.

Run `python3 docs/manual/test_manual.py` for the English-only source check. Run it with the private translation directory environment variable for the six-language check. The packaged binary accepts `--manual-reader-test` to qualify the actual local WebKit reader. Each app package renders the same canonical source at build time; nothing is fetched on opening the manual.

The private multilingual package is not a public release or a second distributed product line.
