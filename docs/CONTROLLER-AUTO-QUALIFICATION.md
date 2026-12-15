# Automatic controller backend — 0.39-based candidate

The Raphnet Dual GC/N64 to USB v3.6 enumerates as two Generic Desktop gamepad interfaces (289b:0063). On the test M1 Pro, the identical Classic HID implementation opened successfully and enumerated both ports; GameController returned zero controllers. This establishes host enumeration, not a physical button/axis or race test.

Automatic is the new default for legacy GameController preferences. Existing Classic USB HID selections remain manual. Explicit manual GC and HID overrides persist. Auto prefers detected Raphnet or recognized Bliss-Box adapters; otherwise it uses an extended GameController whenever available, falling back to Classic HID. Only one backend supplies gameplay inputs. Auto polls no more than four times per second while sampling; a backend change clears assignments, calibration session and held inputs through the existing release gate. Dual Raphnet ports may include an empty port; use Smart Assign to select the actual controller. Mixed simultaneous HID/GC gameplay and new adapter-specific firmware controls are not implemented.

Native preview-check, configuration migration and controller regression tests passed. Six offline manual sources validated; translations remain in private backup. A physical joystick-button and axis check is still required. No Sparkle or installed application binary changes. The current installed 0.39 preference was switched to Classic USB HID as an immediate workaround.

## Local follow-up — 15 December 2026

A live nonexclusive HID probe linked the production `classic_hid.c` and observed physical inputs on the Raphnet first interface: 314 observations including 102 distinct button masks, nine direction states, horizontal range -1.000 to +0.913, vertical range -1.000 to +0.975. The second interface remained neutral. The user operated the attached controller during the probe; button labels and in-game routing are not yet qualified. No adapter firmware operations were performed.

The 0.39-based source candidate was staged from the previously installed 0.39 bundle, with the freshly compiled executable and all six revised manuals. Ad-hoc signing verification, packaged configuration and native manual tests passed. The previous installed bundle and preferences were backed up locally. Automatic was selected and read back before opening the candidate from the regular Applications location. Its bundle version remains 0.39/39: this is a local hotfix, not a new Sparkle release. Sparkle feed unchanged. In-game verification remains pending.
