# Project continuity and checkpoint rules

The project owner requires development work to be saved to GitHub at every meaningful milestone and before switching chats or workspaces.

- Inspect the current branch, remote HEAD, existing changes, and latest continuity notes before changing code. Preserve unrelated work and previously validated versions.
- Save source, build scripts, test code, reproducible test results, technical decisions, limitations, and next steps. Update the relevant continuity notes and README.
- At each milestone, run available tests, commit intended changes, push to the authorized GitHub repository, and verify the remote commit. Report the branch, hash, and test status. If access or a push fails, preserve work locally and report the failure explicitly.
- Never commit credentials, ADFs, Kickstart ROMs, proprietary assets, extracted game code, memory dumps, private logs, or personal information. Keep restricted material in a separate private backup.
- Keep reusable Amiga hardware/runtime components separate from game-specific boot, loading, assets, and input scripts. The independent Amiga Recomp Kit and experimental Paula PCM model now exist. Keep generic fixes synchronized through tested, pinned commits; host playback, hardware-accurate audio and native translation remain pending.
- Preserve history and stable versions. Use focused commits and separate experimental branches when appropriate. Do not force-push or delete previous versions without explicit authorization.

These instructions apply when development work is performed; they do not enable background synchronization.
