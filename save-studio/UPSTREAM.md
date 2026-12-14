# Reusable Backup Engine provenance

Canonical implementation: RetroShopPT/AmigaRecompKit, feature/save-trainer-engine-01, commit a2cb72f4da61c8c4858178bea7489590da609f91, save-studio/BackupEngine.swift. The vendored source is byte-for-byte identical to that commit, because the parallel kit/submodule integration worktree is not yet committed. Keep game policy in preview/LotusSaveStudio.swift; replace this pinned copy with the shared kit integration once qualified. TrainerEngine belongs to the kit; no real-game trainer or savestate API is exposed here.
