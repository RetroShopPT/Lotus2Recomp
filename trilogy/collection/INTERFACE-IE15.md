# IE15 on the Trilogy collection

For the combined 0.1.6 build, use the [IE15 and MG-03C instructions](IE15-STEREO.md) and its updated runtime pin. The following record describes the 0.1.5 interface parent.

Development build 0.1.5, 15 December 2026. This branch starts at the D12 and IE14 pause integration `e0ef4c74684f03567109efee59817169faad6b84`. It preserves the separate Lotus II application and its update channel.

## Source revisions

- The vendored `trilogy/interface/Interface*.swift` files match [AmigaRecompKit IE15](https://github.com/RetroShopPT/AmigaRecompKit/commit/790364ab2f6ed6552e940022592d3d4c81f6e57c). The new shared components provide the virtual keyboard, the scoped search coordinator, the notification queue and its SwiftUI view.
- The C Session Engine and AppKit pause overlay use [the existing ARK pin](https://github.com/RetroShopPT/AmigaRecompKit/commit/d66c0e9dc7a2ff13098c8f9953564289e49985ef). The prebuilt Musashi revision is `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.
- The preview renderer, collection runtime and reference worker are unchanged. The new development identifier ends in `.ie15.qualification`. It has its own defaults. To reuse settings, export the earlier visual library and import it explicitly while the new session is stopped.

## Editing and feedback

Open the catalog to select a card. Selection does not launch a worker. Open Visual Studio while the Lotus II Metal preview is paused and the outstanding request is complete. Search opens the shared keyboard. The macOS keyboard button also supports native text input. After typing, choose Done on the virtual keyboard to submit. A second Done control stays visible below a scrolled grid. Back cancels the edit and keeps the previous query.

The keyboard row in Visual profiles offers Save current and Rename. The native fields remain available. Confirming a profile name writes the current, verified selections or renames the chosen profile. A matching editor ID, session, page, library and readback are required. The host checks for external library changes before accepting a text result or recalling a profile. Actual saves still use the store's exact snapshot comparison and readback. A changed or unreadable store requires reopening the editor. The store does not provide a multi-process lock.

The footer shows the highest-priority pending notice with localized severity and action. The host posts success after persistence or renderer readback. The feedback expires on the host's monotonic clock. Errors remain in the sheet after the banner expires. The banner has no hit targets and leaves Back accessible. Closing the studio clears pending edits and notifications and leaves the worker paused.

## Experimental controller route

The key catalog or Visual Studio sheet samples the first macOS extended gamepad at a nominal 60 Hz on the main run loop. It retains that device until disconnection or a focus reset. The D-pad and left stick move, A confirms, and B returns. The stick uses distinct engage and release thresholds. Mixed inputs are inhibited. Directions repeat after a delay. Confirm and Back require a fresh press.

The router requires neutral after focus changes, reconnection and changing between a draft and a keyboard. Text fields, modal dialogs, native menus and the native profile panel retain control. Mouse or keyboard is still needed for the host, tabs and native profile actions. No input is forwarded to the guest. The app does not initiate pairing, rumble or a firmware operation.

## Reproduction on Apple Silicon

Set `ARK` to a checkout containing the pinned session and pause sources, `MUSASHI` to the built revision, `MANUALS` to the private 0.1.5 directory with all seven editions and `REFERENCE` to your own supported reference disk. The shared UI test uses a separate checkout at the IE15 pin.

```sh
(cd "$IE15_KIT" && IE15_RENDER=1 sh interface-engine/check.sh)
TRILOGY_IE15_RENDER=1 sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$REFERENCE" "$MANUALS"
python3 trilogy/manual-reader/package.py --ark-source "$ARK" --musashi "$MUSASHI" \
  --localizations "$MANUALS" --output 'build/Ultimate Lotus Trilogy - 0.1.5 IE15 Qualification.app'
```

Set `TRILOGY_IE15_PREVIEW_DIR` to an existing empty private folder during the render test to keep synthetic UI samples. The test lays out the real SwiftUI view in an offscreen AppKit window and checks bitmap bounds and adaptive keyboard columns. A basic SwiftUI image export could omit virtualized keys and AppKit controls even when the dimensions were correct. The private images contain UI fixtures only.

## Remaining checks

A physical gamepad, hot-plug on hardware, live text composition, controller firmware, visual review of all languages, gameplay input, two-player races and audible playback require separate checks. Only the Lotus II diagnostic adapter is active. The app is for local qualification. No release, installed copy, updater, game image or private translated manual belongs in the source commit.
