# MG-03A — Lotus I and III reference research

The collection has a three-title catalog, but only the existing Lotus II
reference adapter is enabled. No title is identified from a filename or
from an unknown ADF hash.

## Lotus Esprit Turbo Challenge (1990)

The public WHDLoad installer documentation lists two disk editions and a
Lotus Trilogy CD32 edition. It also documents self-modifying code, cache
compatibility, Blitter wait changes and keyboard/interrupt handling.
These are investigation targets, not proof that the original floppy
versions have identical requirements. The new port should establish its
own reference on a lawful, exact, original image before using any patches.

Source: [WHDLoad Lotus Esprit Turbo Challenge install notes, v1.1](https://www.whdload.de/games/LotusEspritTC.html).

## Lotus II and Lotus III

The Lotus II installer documents several distinct editions. The current
worker recognizes one existing exact disk baseline; do not broaden its
hash policy based on installer compatibility.
Source: [WHDLoad Lotus II notes](https://www.whdload.de/games/Lotus2.html).

For Lotus III, establish an independent reference including course
generation, two-player behavior, timing and original disk handling.
Source: [WHDLoad Lotus III install notes](https://www.whdload.de/games/Lotus3).

## Reference acquisition and gates

1. Use the user's lawfully obtained original image(s); do not download
   unknown game archives or bundle copyrighted material.
2. Run `python3 trilogy/collection/reference_inventory.py /private/game.adf`.
   It reads one DD ADF, returns size, SHA-256 and standard boot metadata,
   and never exports code, assets or screenshots. An unknown image remains
   unqualified even if its boot checksum is valid. For multiple disks,
   explicitly inventory each in order and retain the manifest privately.
3. Identify the loader and exact edition using independent reference
   execution. Measure RAM/chipset assumptions and SMC/Blitter/IRQ behavior.
   Do not reuse the hard-coded Lotus II boot sequence.
4. Implement a separate adapter and worker. Validate against private CPU,
   memory, raster, audio and input reference traces; only then enable the
   title in the catalog.
5. Exercise actual title switching, return and full 1P/2P races before
   calling the Trilogy playable.

During this checkpoint the old Lotus II ADF was absent from its former
local location. No standalone Lotus I ADF was found in the inspected
local project and Amiga directories. No original data or MiSTer storage
was modified. Restore or select an authorized reference manually when
available. Current process tests use generated synthetic fixture bytes;
they do not execute Lotus I, II or III. The previous MG-02 real-game
Lotus II trace remains historical evidence.

## MG-03B follow-up

The exact Lotus II reference image was recovered in the existing private
research area and matched the previously recorded SHA-256. It was used
for local qualification only. No original Lotus I image has been located
in the inspected project/media paths. Lotus I and III remain unavailable;
do not enable them based on the Lotus II result.
