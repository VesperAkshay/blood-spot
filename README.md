<p align="center">
  <img src="assets/hero.svg" alt="Blood Spot v0.2.1" width="100%"/>
</p>

<p align="center">
  <a href="https://github.com/VesperAkshay/blood-spot/releases/tag/v0.2.1"><img src="https://img.shields.io/badge/release-v0.2.1-1A392A?style=flat-square&labelColor=10251B&color=F4F2EC" alt="Release v0.2.1"/></a>
  <a href="https://github.com/VesperAkshay/blood-spot/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/VesperAkshay/blood-spot/ci.yml?branch=main&style=flat-square&labelColor=10251B&color=254C39&label=windows%20ci" alt="Windows CI"/></a>
  <img src="https://img.shields.io/badge/blood-0.0.28%20pinned-254C39?style=flat-square&labelColor=10251B" alt="Blood 0.0.28 pinned"/>
  <img src="https://img.shields.io/badge/tests-58%2F58%20passed-254C39?style=flat-square&labelColor=10251B" alt="58/58 tests passed"/>
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-254C39?style=flat-square&labelColor=10251B" alt="Windows 10/11 x64"/>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-254C39?style=flat-square&labelColor=10251B" alt="MIT License"/></a>
</p>

<p align="center">
  <strong>Native Windows 10/11 floating file search bar written from scratch in <a href="https://github.com/anomalyco/blood">Blood</a>.</strong><br/>
  Zero external dependencies · No Everything SDK · No WSL · No Electron · No WebView · Split-privilege by design.
</p>

<p align="center">
  <img src="assets/demo.gif" alt="Blood Spot live demo: Alt+Space opens Recent files, typing explorer returns explorer.exe in 0.39 ms, and typing chrme matches chrome.exe via typo tolerance" width="800"/>
</p>
<p align="center">
  <sub>Live capture on Windows 11 (1.37M indexed NTFS entries): <code>Alt+Space</code> → Recent → <code>explorer</code> (<strong>206 hits · 0.39 ms</strong>) → <code>Ctrl+A</code> → <code>chrme</code> typo (<code>chrome.exe</code>) → open.</sub>
</p>

> **Before You Install**
> - **Why `indexer.exe` needs Administrator:** Reading the raw NTFS MFT and live USN Change Journal (`GENERIC_READ` only) requires elevation — it never modifies or deletes files, and the search UI (`spotlight.exe`) **never runs elevated**.
> - **Unsigned binaries & SmartScreen:** Releases are currently unsigned, so Windows SmartScreen may warn on first run. Verify your download against `SHA256SUMS.txt` attached to each GitHub Release.
> - **Local NTFS only:** Indexes local NTFS drives (`C:` by default). No ReFS, FAT/exFAT, or network shares.

**Contents:** [Highlights](#highlights) · [Benchmarks](#benchmarks) · [Query Engine](#query-engine--ranking) · [Recent & Frecency](#recent-files--learned-frecency) · [Architecture](#architecture--security) · [Startup Lifecycle](#startup--usn-lifecycle) · [Install](#install--auto-start-windows-admin) · [Controls & Config](#controls--configuration) · [Build & Test](#build-from-source--testing) · [Troubleshooting](#troubleshooting--faq) · [Roadmap](#known-limitations--roadmap)

---

## Highlights

- **Own NTFS engine:** Direct read-only `FSCTL_ENUM_USN_DATA` initial scan + live `FSCTL_READ_USN_JOURNAL` updates (`0.00%` idle CPU, zero dropped events in a 50,000-file create/delete stress test).
- **Compact verified cache (`BSIDX001 v2`):** `index.bin` is **`51.4 MB`** with `index_junk=false` (`1.36M` entries) — down from `78.0 MB` (`1.75M` full `v0.1.0` baseline, which loaded in **`55 ms`** / `144 ms` wall-clock to `READY`).
- **Incremental SIMD search:** Case-insensitive 32-byte SIMD scan (`std.simd.u8x32`) directly over one contiguous UTF-8 buffer (**zero lowercase copy**, `44.2 B/entry`), narrowed by a 50,000-entry `SearchCache` (`0.19 ms` on `explo`).
- **Native Win32 GDI UI (zero external deps):** **`0.64 MB`** `spotlight.exe`, **`1.25–1.95 MB`** hidden idle `PrivateWS`, **`0` GPU DLLs**, and **`24` loaded modules** — `pkg/ui` and D3D12 are completely removed.
- **Everything-grade query grammar:** Multi-term AND, `!exclude`, `"quoted phrase"`, `ext:` / `*.pdf`, `folder:` / `file:`, `path:` / `\`, `case:`, `-400` noise extension penalty, Unicode case-folding, and Damerau-Levenshtein typo tolerance (`chrme` → `chrome.exe`).
- **Recent files & learned frecency:** Empty bar shows recently touched files (`RecentRing`, `BSREC001`, `OP_RECENT = 3`), while `%APPDATA%\BloodSpotlight\history.tsv` learns what you open (`+450` exact-query affinity).
- **Real Windows icons & full editing:** Native Win32 `SHGetFileInfoW` icons cached off the UI thread (60-slot LRU), full text editing (`Space`, `Backspace`, `Ctrl+A`, `Ctrl+V`, `Ctrl+Backspace`, caret navigation, IME), and `ferric.tech` `IRN`/`PPR` themes.
- **Split-privilege security:** Elevated indexer accepts **only** `Status (1)`, `Search (2)`, and `Recent (3)` over a user-SID-only named pipe; opening and revealing files always run in the **non-elevated UI** via `ShellExecuteW` / `SHOpenFolderAndSelectItems`.

---

## Benchmarks

All numbers measured live on **Windows 11 (`10.0.26300`)**, local NTFS `C:\`. Current `v0.2.0` default (`index_junk=false`) indexes **`1,362,441` entries** (`1,147,376` files, `215,065` directories). Earlier `v0.1.0` full-corpus baselines (`index_junk=true`, **`1,750,470` entries**) are explicitly labeled below.

<p align="center">
  <img src="assets/benchmarks.svg" alt="Fig. 2 — Blood Spot measured benchmarks" width="100%"/>
</p>

### Memory Footprint (`PrivateWS` — matches Task Manager)

| Process / State | `PrivateWS` | Idle CPU | Notes |
| --- | ---: | ---: | --- |
| `indexer.exe` (`v0.2.0`, `index_junk=false`, `1.36M` entries) | **`52.8 MB`** | **`0.00%`** | `51.4 MB` v2 index (`WS=58.1 MB`), live USN |
| `spotlight.exe` (`v0.2.0`, hidden, idle) | **`1.25–1.95 MB`** | **`0.00%`** | Native Win32 GDI (`0` GPU DLLs, `24` modules, `0.64 MB` exe) |
| **Combined idle (hidden, `v0.2.0`)** | **`54.7 MB`** | **`0.00%`** | **6.7× lighter than baseline (−85.2%)** |
| `spotlight.exe` (visible, 9 rows + real icons, `IRN`) | `5.9 MB` | — | Native Win32 GDI |
| `spotlight.exe` (visible, 9 rows + real icons, `PPR`) | `5.2 MB` | — | Native Win32 GDI |
| *Previous `v0.1.0` (`pkg/ui` D3D12 + `TIER_JUNK`, `1.75M`)* | *`168.7 MB`* | — | `indexer.exe` `75.6 MB` + UI `93.1–96.8 MB` |
| *Baseline: Everything + Flow Launcher* | *`369.0 MB`* | — | Measured on same PC |

Index breakdown (48-bit MFT binary search, no `FrnMap` hash table):
- **`v0.1.0` full corpus (`1,750,470` entries, `index_junk=true`):** `names` `40.2 MB` (`24.2 B/entry`, single UTF-8 buffer) + `entries` `19.9 MB` (`12.0 B/entry`) + `frns` `13.2 MB` (`8.0 B/entry`) = **`74.3 MB`** (`44.2 B/entry`, `58.4 B/file`; `index.bin` `78.0 MB`).
- **`v0.2.0` default (`1,362,441` entries, `index_junk=false`):** Drops `TIER_JUNK` while keeping `TIER_WINSXS_EXE` → `index.bin` **`51.4 MB`** (`53,905,205 B`).

> **Long-uptime honesty note:** `spotlight.exe` starts at `1.25–1.95 MB` `PrivateWS` (`121` handles). In one 2.5-hour live check we observed `11.31 MB` / `679` handles (tracked for handle-leak auditing in `v0.2.1` / `v0.3.0`).

### `v0.2.0` Live Query Benchmarks

Measured live against `indexer.exe` (`PID 1496`, `1,362,441` entries, `index_junk=false`, `51.4 MB` `CACHE_VERSION=2`):

| Query | Matches | `server_search` | Top Result |
| --- | ---: | ---: | --- |
| `e` → `ex` → `exp` | `819k` → `77k` → `7.5k` | `34.3 ms` → `9.8 ms` → `7.2 ms` | `expand.exe` |
| `expl` → `explo` → `explorer` | `459` → `264` → `206` | `1.09 ms` → **`0.19 ms`** → **`0.41 ms`** | `C:\Windows\explorer.exe` |
| `windows explorer` (multi-term AND) | `36` | **`8.22 ms`** | `3 - Windows Explorer.lnk` |
| `chrome !dll !browser` (negation) | `828` | **`4.47 ms`** | `chrome.exe` |
| `ext:pdf resume` (filter + AND) | `67` | **`5.06 ms`** | `Resume.pdf` |
| `folder:downloads` (kind filter) | `21` | **`4.15 ms`** | `.grok\downloads` |
| `chrme` (typo fallback) | `5` | `34.39 ms` | `chrome.exe` |
| `a` (worst-case 1-char scan) | `702,366` | `39.18 ms` | `Antigravity.lnk` |
| `OP_RECENT` (empty bar) | `1` (fresh install) | `5.21 ms` RTT | Filtered cache-free recents |

### Search Latency — Before vs After `O(T²)` Tail-Dedup Fix (`v0.1.0`, `1.75M` entries)

| Query | Matches | Before (`server_search`) | **After (`server_search`)** | Pipe RTT | Speedup |
| --- | ---: | ---: | ---: | ---: | ---: |
| `explorer` | `774` | `58.2–111.7 ms` | **`6.80–8.28 ms`** | `17.9–22.5 ms` | **~10×** |
| `terminal` | `477` | `67.1–135.5 ms` | **`6.02–6.40 ms`** | `8.2–21.3 ms` | **~15×** |
| `chrome` | `915` | `65.6–76.1 ms` | **`6.74–7.07 ms`** | `22.1–22.7 ms` | **~10×** |
| `settings` | `3,735` | `87.0 ms` | **`8.60 ms`** | `16.7 ms` | **~10×** |
| `exe` | `13,942` | `85.9 ms` | **`8.28 ms`** | `20.4 ms` | **~10×** |
| `a` | `932,751` | `134.3 ms` | **`34.27–34.90 ms`** | `38.7 ms` | **~4×** |

---

## Query Engine & Ranking

<p align="center">
  <img src="assets/query-engine.svg" alt="Fig. 3 — Multi-Term Query Pipeline and Frecency Ranking Model" width="100%"/>
</p>

Implemented in pure Blood (`index/query.blood` + `index/search.blood`):

| Syntax | Example | Behavior |
| --- | --- | --- |
| Multi-term AND | `windows explorer` | All whitespace-separated tokens must match |
| Exclude / Negate | `chrome !dll !browser` | Drops entries matching negated tokens (or `!"foo bar"`) |
| Quoted phrase | `"visual studio"` | Literal substring match including spaces |
| Extension filter | `ext:pdf resume` or `*.pdf` | Suffix filter (also supports `!ext:dll` / `!*.dll`) |
| Kind filter | `folder:downloads` / `file:report` | Restricts results to directories or files only |
| Path match | `path:downloads` or `src\main` | Lazy full-path substring check against candidates |
| Case-sensitive | `case:ReadMe` | Overrides default case-insensitive matching |
| Noise penalty | *(automatic)* | `−400` score on `.dll`, `.pyd`, `.sys`, `.browser`, `.mui`, `.cat`, `.pak`, `.dat`, `.etl` unless requested |
| Unicode fold | `café` ↔ `CAFÉ` | Non-ASCII fallback keeping ASCII `u8x32` SIMD fast path untouched |
| Typo tolerance | `chrme` → `chrome.exe` | Damerau-Levenshtein (`d ≤ 1` for len 3–5, `d ≤ 2` for len ≥ 6) over `TIER_HOT_APP` / `TIER_PROG` only when normal hits `< 5` |

---

## Recent Files & Learned Frecency

- **Empty-bar `RECENT` view:** `indexer.exe` tracks the last **`200`** unique created/renamed FRNs inside `RecentRing` (`index/recent.blood`, `< 5 KB` RAM), persisted atomically to `C:\ProgramData\BloodSpotlight\recent.bin` (`BSREC001`, `16 B` header + `17 B/entry`). The UI fetches up to 20 entries over read-only **`OP_RECENT = 3`**, displays a crisp `RECENT` patina header with relative ages, and filters out Blood Spot's own `C:\ProgramData\BloodSpotlight\` cache files.
- **Learned ranking (`spotlight/history.blood`):** When `learn_history=true` (default), launches are stored in `%APPDATA%\BloodSpotlight\history.tsv` (500-entry LRU). Scores combine recency decay (**`+280`** ≤ 1 day, **`+180`** ≤ 7 days, **`+90`** ≤ 30 days, **`+30`** older) with a **`+450` exact-query affinity** boost so items you frequently pick jump straight to `#1`.

---

## Architecture & Security

<p align="center">
  <img src="assets/architecture.svg" alt="Fig. 1 — Split-Privilege NTFS Indexing and IPC Model" width="100%"/>
</p>

<p align="center">
  <img src="assets/security-boundary.svg" alt="Fig. 5 — Security Boundary, Pipe Allowlist and Cache Integrity" width="100%"/>
</p>

- **Read-only on NTFS:** `indexer.exe` opens `\\.\C:` with `GENERIC_READ` only — never modifies or deletes files.
- **Hardened named pipe (`\\.\pipe\BloodSpotlight.Index.v1`):** Protected DACL restricted strictly to your user SID (`D:P(A;;GA;;;<USER_SID>)`), `PIPE_REJECT_REMOTE_CLIENTS`, and `FILE_FLAG_FIRST_PIPE_INSTANCE`. The UI verifies the server PID is both **elevated** and running under the **same user SID** before sending queries.
- **Strict IPC allowlist (`ipc/proto.blood`):** Bounded binary protocol accepts **only** **`Status (1)`**, **`Search (2)`**, and **`Recent (3)`**. Opcodes `4..255` return `ERR_BAD_OPCODE`. Caps: `1,024 B` request, `256 B` query, `20` results, `64 KiB` response.
- **Safe shell execution:** `Enter` (`ShellExecuteW`) and `Ctrl+Enter` (`ILCreateFromPathW` + `SHOpenFolderAndSelectItems`) execute exclusively inside the **non-elevated** UI process with raw UTF-16 paths — never builds command strings. Safe for spaces, `&`, `"`, `%`, and Unicode.
- **Privacy filter:** `show_other_users=false` by default filters other users' profiles (e.g. `C:\Users\proof`, `C:\Users\CodexSandboxOffline`, `C:\Windows\ServiceProfiles`) **inside the indexer**, while keeping shared `C:\Users\Public` visible.
- **Explicit disk ACLs (`/inheritance:r`):** Both `C:\Program Files\BloodSpotlight` and `C:\ProgramData\BloodSpotlight` grant `SYSTEM` & `Administrators`: Full and `BUILTIN\Users`: Read & Execute only (inherited `Users` write and `CREATOR OWNER` ACEs are stripped).
- **Single FFI boundary:** All Win32 bindings live inside `win32/` (`allow_ffi: true`); `index/` and `ipc/` are pure Blood with zero FFI and zero host capabilities.
- **Dev flag guard:** `--stop-file` is ignored unless `--dev` is explicitly passed.

---

## Startup & USN Lifecycle

<p align="center">
  <img src="assets/startup-lifecycle.svg" alt="Fig. 4 — Cold Scan, Verified Cache (BSIDX001 v2) and Live USN Lifecycle" width="100%"/>
</p>

| Phase | Cold (no cache) | Warm (verified cache) |
| --- | ---: | ---: |
| Pipe ready (`Status(ready=false)`) | `< 5 ms` | `< 5 ms` |
| Cache load + 64-bit checksum verify (`v0.1.0` `78.0 MB` cache) | `CACHE_MISS` | **`55 ms`** |
| USN journal delta replay | `0 ms` (`20` events) | **`0 ms`** (`0` events) |
| Cache save (atomic `tmp → MoveFileExW`, `1 MiB` chunks) | `56–72 ms` | — |
| **Wall-clock to `READY` (`v0.1.0` benchmark)** | `8,216 ms` (`5,741 ms` warm MFT) | **`144 ms`** (**57× faster**) |
| Peak RAM during load (`PeakWS`) | `94.0 MB` | **`80.3 MB`** |

> **Honesty note:** The `v0.2.0` first cold scan + save + `READY` (`index_junk=false`, `51.4 MB` v2 cache) measured `13,908 ms` under post-install I/O contention; warm v2 cache load has not yet been re-benchmarked separately (expected ≤ `55 ms` since the file is 34% smaller).

- **BSIDX001 v2 validation (`104 B` header):** Verifies magic (`BSIDX001`), `CACHE_VERSION = 2`, drive, lookup mode, **`index_junk` flag**, volume serial, root FRN, user profile, USN Journal ID, cursor bounds (`first_usn ≤ saved_usn ≤ next_usn`), ascending 48-bit MFT order, entry bounds, and a 64-bit checksum. Flipping 1 byte immediately triggers `CACHE_MISS` and falls back to a full scan.
- **50,000-file live stress test:** Created & deleted 50,000 files (50 subdirs × 1,000 files) while `indexer.exe` watched live USN events (`150,215` events, 1 compaction in **`50 ms`**, `dead_bytes: 835,194 → 0`, `deleted: 50,064 → 0`). Diff against a fresh scan of `1,743,507` paths: **`0` diffs, `0` remnants**.

---

## Install & Auto-Start (Windows Admin)

### One-Click Installer (Recommended — `v0.2.1`)

Download from [GitHub Releases (`v0.2.1`)](https://github.com/VesperAkshay/blood-spot/releases/tag/v0.2.1):
- **`BloodSpot-Setup-v0.2.1-win-x64.exe`** — Inno Setup 6 wizard explaining permissions upfront, theme choice (`Iron` / `Paper`), logon auto-start, explicit ACL lock-down, and `Priority=4` per-user scheduled tasks.
- **`BloodSpot-v0.2.1-win-x64.zip`** — Portable binaries (`indexer.exe`, `spotlight.exe`, `pipe_cli.exe`).
- **`SHA256SUMS.txt`** — Verify checksums before running unsigned binaries:
  ```powershell
  Get-FileHash .\BloodSpot-Setup-v0.2.1-win-x64.exe -Algorithm SHA256
  ```

*`winget` manifests (`1.9.0` schema, `VesperAkshay.BloodSpot`, moniker `blood-spot`) are ready in [`packaging/winget/`](packaging/winget/). Internal install/cache/config paths (`BloodSpotlight`) stay unchanged for seamless upgrades.*

### Portable Zip / PowerShell Installer

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -TargetUser "$env:USERNAME" -Drive C
```

Registers two per-user `Priority=4` logon tasks strictly for `-TargetUser`:
- `BloodSpotlight-Indexer` (`RunLevel=Highest`, `Delay=0s`)
- `BloodSpotlight-UI` (`RunLevel=Limited`, `Delay=1s`, `--start-hidden`)

### Uninstall (Windows Admin)

Uninstall via **Settings → Apps → Blood Spot**, or run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Program Files\BloodSpotlight\uninstall.ps1"
```

Pass `-RemoveConfig` to also remove `%APPDATA%\BloodSpotlight\config.txt`.

---

## Controls & Configuration

<p align="center">
  <img src="assets/controls-map.svg" alt="Fig. 6 — Keyboard Controls, Index Anatomy and Configuration" width="100%"/>
</p>

### `%APPDATA%\BloodSpotlight\config.txt`

```ini
# Preferred global hotkey chord (auto-fallback: Win+Alt+Space → Ctrl+Shift+Space → Ctrl+Alt+K)
# hotkey=Alt+Space

# Theme: iron (dark default, IRN) or paper (light, PPR)
theme=iron

# Hide other users' profiles (e.g. C:\Users\proof) inside the elevated indexer.
# C:\Users\Public always stays visible.
show_other_users=false

# Index TIER_JUNK system caches/temp entries (default false saves ~23 MB RAM)
index_junk=false

# Learned launch ranking stored in %APPDATA%\BloodSpotlight\history.tsv (500-entry LRU)
learn_history=true
```

### CLI Flags

- **`indexer.exe`:** `<drive>` (`C`), `--show-other-users`, `--index-junk`, `--no-cache`, `--dev`, `--stop-file <path>` (honored only with `--dev`)
- **`spotlight.exe`:** `--hotkey <chord>`, `--theme iron|paper`, `--start-hidden`
- **`pipe_cli.exe`:** `status`, `search <query>`, `recent [limit]`, `test-security`

### Built-in System Entries

Common Windows apps & settings surface immediately with a `SYS` patina tag:
- **Apps:** `Terminal` (`wt.exe`), `Command Prompt` (`cmd.exe`), `PowerShell` (`powershell.exe`), `Task Manager`, `Control Panel`, `Calculator`, `Paint`
- **Settings (`ms-settings:*`):** `Settings`, `Display`, `Sound`, `Network`, `Bluetooth`, `Windows Update`, `Apps`

---

## Build from Source & Testing

Pinned toolchain (never auto-upgraded):
- **Blood:** `v0.0.28` ([`blood-0.0.28-windows-x86_64.zip`](https://github.com/anomalyco/blood/releases/tag/v0.0.28), SHA-256 `096ab95093b94792736121437f43f5eed7a240d14030196c126db79dd1f6aa0b`)
- **LLVM:** `23.1.7` · **MSVC:** `14.39` · **Windows SDK:** `10.0.22621`

```powershell
# Type-check all 6 packages
foreach ($pkg in @("index","ipc","win32","indexer","spotlight","pipe_cli")) { blood check $pkg }

# Run all 58 unit tests
blood test

# Build release binaries
blood build indexer --release -o dist\indexer.exe
blood build spotlight --release -o dist\spotlight.exe
blood build pipe_cli --release -o dist\pipe_cli.exe

# Diagnostics (from a normal non-elevated terminal)
.\dist\pipe_cli.exe status
.\dist\pipe_cli.exe search explorer
.\dist\pipe_cli.exe recent 9
.\dist\pipe_cli.exe test-security
```

---

## Troubleshooting & FAQ

- **Hotkey didn't open the bar:** If `Alt+Space` is claimed by another app (e.g. PowerToys or Flow Launcher), Blood Spot automatically tries `Win+Alt+Space` → `Ctrl+Shift+Space` → `Ctrl+Alt+K` and displays the active chord in the footer bar.
- **UI shows `"Indexing files..."` or `"Reconnecting..."`:** The named pipe opens in `< 5 ms` while `indexer.exe` loads/scans NTFS. Check `.\pipe_cli.exe status` or ensure the `BloodSpotlight-Indexer` task is running in Task Scheduler.
- **Windows SmartScreen warning:** Binaries are unsigned. Compare `Get-FileHash` output with `SHA256SUMS.txt` on the matching GitHub Release before proceeding.
- **How to verify RAM like our benchmarks:** Open Task Manager → *Details* tab → add the **Memory (active private working set)** column (`PrivateWS`) for `indexer.exe` and `spotlight.exe`.
- **Cache not saving in `C:\ProgramData\BloodSpotlight`:** Confirm explicit ACLs with `icacls "C:\ProgramData\BloodSpotlight"` (`SYSTEM:(OI)(CI)(F)`, `Administrators:(OI)(CI)(F)`, `Users:(OI)(CI)(RX)`).

---

## Project Layout

```text
blood-spot/
├── index/          Pure Blood: buffer, 48-bit MFT bsearch, SIMD search, query.blood, recent.blood, journal, BSIDX001 v2 cache
├── ipc/            Pure Blood: strict bounded binary IPC protocol (Status + Search + Recent allowlist)
├── win32/          Single allow_ffi package: NTFS ioctls, SID/DACL pipe, gdi_ui.blood, ShellExecuteW, icons, cache I/O
├── indexer/        Elevated daemon: immediate pipe + cache load/scan + live 250 ms USN watch + recent.bin
├── spotlight/      Non-elevated native Win32 GDI bar (0 GPU DLLs): editor.blood, history.blood, theme.blood, icons, built-ins
├── pipe_cli/       Diagnostic CLI (status, search, recent, test-security)
├── packaging/      Inno Setup 6 script (installer.iss) and winget 1.9.0 manifest templates
├── assets/         Scientific chalkboard SVGs (hero + Fig. 1–6); demo.gif & screenshots kept on disk
├── bench/          Verification, benchmark, and stress-test scripts
├── .github/        Windows CI (ci.yml) and tagged Release (release.yml) workflows
├── install.ps1     Elevated installer (explicit ACLs + Priority=4 per-user logon tasks)
└── uninstall.ps1   Clean uninstaller
```

---

## Contributing

Issues and PRs are welcome! Please keep the toolchain pinned to **Blood `v0.0.28`** (do not upgrade without discussion), keep all Win32 FFI inside `win32/`, and run `blood check` on all 6 packages plus `blood test` (`58/58` passing) before opening a PR.

---

## Known Limitations & Roadmap

- **Local NTFS drives only** (no ReFS, FAT/exFAT, or network shares) and **single-volume indexing** (`C:` default via `-Drive`).
- **`Terminal` (`wt.exe`) icon** uses Windows' generic execution-alias stub icon because `WindowsApps\wt.exe` is a reparse point.
- **Planned for `v0.3.0`:**
  - Actions menu (`Copy path`, `Run as admin`, `Open terminal here`)
  - Inline calculator directly in the search bar
  - System tray icon + GUI settings window (replacing manual `config.txt` edits)
  - Long-uptime handle/memory audit (`v0.2.1` check)
  - `WindowsApps` package icon extraction, multi-drive NTFS indexing, `winget` submission, and code signing
  - Optional 4-byte packed entries / `mmap`-backed `frns` array for further RAM savings

---

## Changelog & License

- See [CHANGELOG.md](CHANGELOG.md) for the complete **`v0.2.1`**, **`v0.2.0`**, and **`v0.1.0`** history.
- Released under the [MIT License](LICENSE).
