# Changelog

All notable changes to **Blood Spotlight** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.1] - 2027-01-01

### Changed
- **Rebranded as Blood Spot (`blood-spot`)** across the window title, Inno Setup installer (`BloodSpot-Setup-v0.2.1-win-x64.exe`), portable archive (`BloodSpot-v0.2.1-win-x64.zip`), README, scientific chalkboard SVGs, and WinGet manifests (`VesperAkshay.BloodSpot`, moniker `blood-spot`).
- Kept internal install/cache/config paths (`C:\Program Files\BloodSpotlight`, `C:\ProgramData\BloodSpotlight`, `%APPDATA%\BloodSpotlight`), named pipe (`\\.\pipe\BloodSpotlight.Index.v1`), scheduled tasks, and Inno Setup `AppId` unchanged for seamless in-place upgrades.

### Added
- Full green scientific chalkboard SVG suite (`assets/hero.svg`, `benchmarks.svg`, `query-engine.svg`, `architecture.svg`, `security-boundary.svg`, `startup-lifecycle.svg`, `controls-map.svg`) and expanded `README.md` documentation.

## [0.2.0] - 2026-12-31

### Added
- **Pure-Blood Native Win32 GDI UI** (`win32/gdi_ui.blood`, `spotlight/editor.blood`): removed `pkg/ui` and D3D12 completely (`0` external dependencies, `0` GPU DLLs, `24` loaded modules, `0.64 MB` binary). Hidden idle `PrivateWS` dropped **`96.8 MB` → `1.25–1.95 MB`** (**-98.7%**), combined idle **`54.7 MB`** (**6.7× lighter** than Everything + Flow Launcher's `369 MB`).
- **Phase A — Speed & Memory:**
  - `index_junk=false` default (opt-in via `config.txt` or `--index-junk`), dropping `TIER_JUNK` while keeping `TIER_WINSXS_EXE` (`index.bin` **`78.0 MB` → `51.4 MB`**, `indexer.exe` `PrivateWS` **`75.6 MB` → `52.8 MB`**).
  - `CACHE_VERSION = 2` with `index_junk` header flag validation.
  - `SearchCache` incremental narrowing (`50,000`-entry cap ≈ `200 KB`): `expl` **`1.09 ms`**, `explo` **`0.19 ms`**, `explorer` **`0.41 ms`**.
- **Phase B — Everything-Grade Query Engine (`index/query.blood`):**
  - Multi-term AND (`windows explorer`), `!exclude` (`chrome !dll !browser`), `"quoted phrase"`, `ext:pdf` / `*.pdf`, `folder:` / `file:`, `path:` / `\`, and `case:`.
  - Smart `-400` noise extension penalty (`.dll`, `.pyd`, `.sys`, `.browser`, `.mui`, `.cat`, `.pak`, `.dat`, `.etl` unless explicitly requested).
  - Unicode case-insensitive fallback (`café` ↔ `CAFÉ`) keeping ASCII `u8x32` SIMD fast path untouched.
  - Bounded Damerau-Levenshtein typo tolerance (`chrme` → `chrome.exe`) triggered only when normal search returns `< 5` hits.
  - `USN_REASON_HARD_LINK_CHANGE` constant & exclusion test (`win32/ntfs.blood`).
- **Phase C — Daily Driver & One-Click Packaging:**
  - Learned frecency ranking (`spotlight/history.blood`, `%APPDATA%\BloodSpotlight\history.tsv`, 500-entry LRU, recency decay + `+450` query affinity, `learn_history=true` default).
  - Recent files on empty bar (`index/recent.blood` `RecentRing`, `< 5 KB` RAM, atomic `recent.bin`, strict read-only `OP_RECENT = 3` IPC opcode, `pipe_cli recent`, crisp `RECENT` patina header + relative ages).
  - Inno Setup 6 one-click installer (`packaging/installer.iss`), `winget` `1.9.0` manifest templates (`packaging/winget/`), updated `release.yml`, and upfront `README.md` trust block.

### Fixed
- Filtered Blood Spotlight's own `C:\ProgramData\BloodSpotlight\` cache files out of `RecentRing`.

## [0.1.0] - 2026-12-31

First public MVP release of Blood Spotlight — a native Windows 10/11 (x86-64) floating file search bar built in pinned **Blood `0.0.28`**.

### Added
- **Read-only NTFS MFT scanner & compact index (`index/`, `win32/`):**
  - Scans NTFS volumes via `FSCTL_ENUM_USN_DATA` (`GENERIC_READ` only).
  - Single contiguous UTF-8 filename buffer with parent IDs (`~44.2 B/entry`, `~74.3 MB` for `1.75M` entries) and lazy path building only for returned hits.
  - Binary search on low 48-bit MFT record numbers with full 64-bit FRN sequence verification (eliminated the 48 MB `FrnMap` hash table).
  - Precomputed rank tiers (`Entry.flags` bits 4–6), app/shortcut flag (bit 7), and other-user flag (bit 8) with zero extra bytes per entry.
- **Live USN Journal engine (`index/journal.blood`):**
  - Captures journal ID and cursor *before* scanning and replays changes afterward so nothing created during scan is lost.
  - Handles create, delete, rename, move, combined `CREATE|DELETE`, child-before-parent resolution, and recycled MFT sequence reuse.
  - Detects journal wrap, deletion, or ID change and triggers full rescan automatically.
  - Tracks dead name bytes & tombstones with `O(N + D log D)` compaction (`50 ms` on 50k churn, `0` diff vs fresh scan).
  - Zero-CPU kernel wait (`0.00%` idle CPU).
- **Split-privilege named pipe IPC (`ipc/`, `win32/pipe.blood`, `indexer/`, `pipe_cli/`):**
  - Strict bounded binary protocol accepting **only** `Status` and `Search` (caps: `1,024 B` request, `256 B` query, `20` results, `64 KiB` response).
  - `PIPE_REJECT_REMOTE_CLIENTS` and `FILE_FLAG_FIRST_PIPE_INSTANCE` prevent squatting and remote access.
  - Non-elevated client verifies server PID is elevated and shares the exact same user SID before communicating.
- **Verified on-disk index cache (`index/cache.blood`, `win32/cache_io.blood`):**
  - Atomic write (`temp -> MoveFileExW`) in `1 MiB` streaming chunks (`69 ms` save, zero double-RAM spike).
  - Strictly validates magic (`BSIDX001`), version, drive, lookup mode, volume serial, root FRN, user profile, journal ID, USN cursor range, ascending 48-bit MFT order, entry bounds, and 64-bit checksum — falls back to full scan on any mismatch (`55 ms` warm load, `144 ms` wall-clock to `READY`).
  - Indexer opens pipe immediately (`< 5 ms`) and serves `Status(ready=false)` while loading/scanning so UI displays `"Indexing files..."`.
- **Floating UI (`spotlight/`):**
  - Borderless, centered, always-on-top `pkg/ui` floating panel kept hidden via `set_visible(false)` (`6.9 ms` show, zero reopen leak).
  - Configurable global hotkey (`Alt+Space`, auto-fallback to `Win+Alt+Space`, `Ctrl+Shift+Space`, `Ctrl+Alt+K`).
  - Uses `pkg/ui`'s native `View.field` / `ui.TextField` (`Space`, `Backspace`, `Ctrl+A`, `Ctrl+V`, `Ctrl+Backspace`, caret navigation, IME preedit/commit).
  - Queries off the UI thread and drops stale generations so typing never stutters.
  - Non-elevated `ShellExecuteW` open (`Enter`) and `ILCreateFromPathW` + `SHOpenFolderAndSelectItems` reveal (`Ctrl+Enter`) — safe for spaces, `&`, `"`, `%`, and Unicode.
  - Off-UI-thread Win32 shell icon extraction (`SHGetFileInfoW` → 32×32 `BGRA8` D3D12 textures) with a capped 60-slot LRU cache (`240 KB` max).
  - Finalized **`ferric.tech`** design system: `IRN` (Iron dark, default) and `PPR` (Paper light) themes, `2px` oxide top hairline, `3px` oxide left selection bar, filled oxide `ALT+1` chip, patina `SYS` tags, dynamic window height (up to 9 visible rows, scrollable to 20), single-line middle-ellipsized paths, and `Alt+1..9` direct launch.
  - Built-in Windows apps (`Terminal`, `Command Prompt`, `PowerShell`, `Task Manager`, `Control Panel`, `Calculator`, `Paint`) and `ms-settings:*` entries.
- **Installer & Packaging:**
  - `install.ps1` / `uninstall.ps1` install to `C:\Program Files\BloodSpotlight\` with `Priority=4` per-user logon tasks (`Highest` for indexer, `Limited` for UI).
  - GitHub Actions Windows CI (`ci.yml`) and tagged Release (`release.yml`) workflows.
  - Animated `ferric.tech` SVG hero, architecture, and benchmark visuals in `assets/`.

### Fixed
- Swallowed `Space` key in custom input by switching to `pkg/ui`'s `ui.TextField`.
- `O(T²)` tail-deduplication slowdown in `index/search.blood` (added parallel `tail_offs` for `O(1)` latest-name checks) and removed synchronous `GetFileAttributesExW` mtime probes from the search hot path; added bounded 256-entry `WinsxsCache` (**4–15× faster**, `6.0–8.6 ms` normal queries, `34.3 ms` single-char `"a"`).
- `FrnMap` tombstone saturation infinite loop under repeated create/delete churn.
- `recompute_internal_flag` `O(N×K)` full-table scan on live USN creates.
- Overlapped `DisconnectNamedPipe` truncating replies and unreset manual-reset events spinning at 100% CPU.
- `defer` inside `if` immediately unregistering fallback hotkey.
- `C:\Users\Public` erroneously hidden by the `FLAG_OTHER_USER` privacy filter.
- `v.text` ignoring `bg`/`border`/`pad` on `ALT+1..9`, `IRN`/`PPR`, and `SYS` badges (wrapped in `v.row` boxes).
- Long paths wrapping and clipping inside fixed `51pt` rows (added `shorten_path_mid`).
- Cold-start cache save skipped when USN events replayed during the initial scan (now compacts before saving).
- Inherited write ACEs (`BUILTIN\Users:(CI)(WD,AD,WEA,WA)` and `CREATOR OWNER`) on `C:\ProgramData\BloodSpotlight` (now stripped with `/inheritance:r` + `/remove:g`).

### Security
- Split-privilege architecture: UI never runs elevated; indexer never opens/executes/writes/deletes user files.
- `D:P(A;;GA;;;<USER_SID>)` pipe DACL, `PIPE_REJECT_REMOTE_CLIENTS`, `FILE_FLAG_FIRST_PIPE_INSTANCE`, and client elevation/SID verification.
- Explicit-only ACLs on `C:\Program Files\BloodSpotlight` and `C:\ProgramData\BloodSpotlight` (`SYSTEM` & `Administrators`: Full; `Users`: RX only).
- `show_other_users=false` default filter in the indexer.
- `--stop-file` restricted strictly to `--dev` builds.
