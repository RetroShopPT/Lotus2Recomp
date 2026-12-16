# macOS Game Mode qualification

The app declares `LSApplicationCategoryType=public.app-category.games` and already uses native AppKit full screen (`fullScreenPrimary`, `toggleFullScreen`). These are eligibility measures, not proof that macOS has enabled Game Mode. The OS controls activation and the user may disable it. Do not use private APIs or claim an active state from full screen alone.

On Apple Silicon, launch the packaged candidate, enter native full screen and inspect the macOS Game Mode indicator. Record the observed state manually. Compare identical PAL and NTSC workloads with Game Mode enabled and disabled, using repeated runs, the same engine, display settings and power conditions. Report wall time, process CPU time, field pacing and audio underruns separately. Do not infer Game Mode state from benchmark performance.
