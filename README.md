<p align="center">
  <img src="assets/hero.svg" alt="Blood Spotlight v0.2.0" width="100%"/>
</p>

<p align="center">
  <a href="https://github.com/VesperAkshay/blood-spot/releases/tag/v0.2.0"><img src="https://img.shields.io/badge/release-v0.2.0-D94E28?style=flat-square&labelColor=1F1E1C" alt="Release v0.2.0"/></a>
  <a href="https://github.com/VesperAkshay/blood-spot/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/VesperAkshay/blood-spot/ci.yml?branch=main&style=flat-square&labelColor=1F1E1C&color=6A9985&label=windows%20ci" alt="Windows CI"/></a>
  <img src="https://img.shields.io/badge/blood-0.0.28%20pinned-E0784F?style=flat-square&labelColor=1F1E1C" alt="Blood 0.0.28 pinned"/>
  <img src="https://img.shields.io/badge/tests-58%2F58%20passed-6A9985?style=flat-square&labelColor=1F1E1C" alt="58/58 tests passed"/>
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-A39C90?style=flat-square&labelColor=1F1E1C" alt="Windows 10/11 x64"/>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-E9E5DD?style=flat-square&labelColor=1F1E1C" alt="MIT License"/></a>
</p>

<p align="center">
  <strong>Native Windows 10/11 floating file search bar written from scratch in <a href="https://github.com/anomalyco/blood">Blood</a>.</strong><br/>
  Zero external dependencies · No Everything SDK · No WSL · No Electron · No WebView · Split-privilege by design.
</p>

<p align="center">
  <img src="assets/demo.gif" alt="Blood Spotlight v0.2.0 10-second demo: hotkey, RECENT, incremental explorer, chrme typo fix, windows explorer multi-term AND, open" width="820"/>
</p>

> **Before You Install**
> - **Why `indexer.exe` needs Administrator:** Reading the raw NTFS MFT and live USN Change Journal (`GENERIC_READ` only) requires elevation — it never modifies or deletes files, and the search UI (`spotlight.exe`) **never runs elevated**.
> - **Unsigned binaries & SmartScreen:** Releases are currently unsigned, so Windows SmartScreen may warn on first run. Verify your download against `SHA256SUMS.txt` attached to each GitHub Release.
> - **Local NTFS only:** Indexes local NTFS drives (`C:` by default). No ReFS, FAT/exFAT, or network shares.

---

## Highlights

- **Own NTFS engine:** Direct read-only `FSCTL_ENUM_USN_DATA` initial scan + live `FSCTL_READ_USN_JOURNAL` updates (`0.00%` idle CPU, zero dropped events in a 50,000-file create/delete stress test).
- **Instant warm startup:** Verified on-disk cache (`BSIDX001`) loads **1.75M entries in `55 ms`** (`144 ms` wall-clock to `READY`) with USN delta replay — **57× faster** than cold scan.
- **Sub-10 ms SIMD search:** Case-insensitive 32-byte SIMD scan (`std.simd.u8x32`) directly over one contiguous UTF-8 buffer — **zero lowercase copy**, **`44.2 B/entry`**.
- **Native Win32 GDI UI (zero external deps):** `0.61 MB` binary, **`1.24 MB` hidden idle `PrivateWS`**, **`0` GPU DLLs**, and **`24` loaded modules** — `pkg/ui` and D3D12 are completely removed.
- **Real Windows icons, off the UI thread:** Native Win32 `SHGetFileInfoW` icons cached cleanly with full text editing (`Space`, `Backspace`, `Ctrl+A`, `Ctrl+V`, `Ctrl+Backspace`, caret navigation, and IME support).
- **`ferric.tech` design language:** Sharp `0px` foundry geometry, `IRN` (Iron dark, default) and `PPR` (Paper light) themes, dynamic window height, single-line middle-ellipsized paths, and `Alt+1..9` direct launch.
- **Split-privilege security:** Elevated indexer accepts **only** `Status` and `Search` over a user-SID-only named pipe; opening and revealing files always run in the **non-elevated UI** via `ShellExecuteW` / `SHOpenFolderAndSelectItems`.

---

## Screenshots

| **Iron Dark (`IRN`) — `explorer`** | **Iron Dark (`IRN`) — `terminal` (`SYS` apps)** |
| :---: | :---: |
| ![Iron dark theme showing explorer results and Win32 icons](assets/screenshots/irn-explorer.png) | ![Iron dark theme showing built-in Windows Terminal, CMD, and PowerShell](assets/screenshots/irn-terminal.png) |

| **Paper Light (`PPR`) — `chrome`** | **Compact Empty Bar (`IRN`)** |
| :---: | :---: |
| ![Paper light theme showing chrome results and oxide ALT+1 chip](assets/screenshots/ppr-chrome.png) | ![Compact empty search bar showing 1,750,173 indexed entries](assets/screenshots/irn-empty.png) |

---

## Benchmarks

All numbers measured live on **Windows 11 (`10.0.26300`)**, local NTFS `C:\` with **`1,750,470` entries** (`1,327,507` files, `422,963` directories).

<p align="center">
  <img src="assets/benchmarks.svg" alt="Blood Spotlight v0.2.0 measured benchmarks" width="100%"/>
</p>

### Memory Footprint (`PrivateWS` — matches Task Manager)

Current verified `v0.2.0` footprint with the native Win32 GDI UI (**zero GPU DLLs**, **`24` loaded modules**, **`0.64 MB`** `spotlight.exe`) and `index_junk=false` (`1,362,441` searchable entries, `51.4 MB` `CACHE_VERSION=2`):

| Process / State | `PrivateWS` | Idle CPU | Notes |
| --- | ---: | ---: | --- |
| `indexer.exe` (`index_junk=false`, `1.36M` entries) | **`52.8 MB`** | **`0.00%`** | `51.4 MB` index (`WS=58.1 MB`), live USN |
| `spotlight.exe` (hidden, idle) | **`1.25–1.95 MB`** | **`0.00%`** | Native Win32 GDI (`0` GPU DLLs, `24` modules) |
| **Combined idle (hidden, `v0.2.0`)** | **`54.7 MB`** | **`0.00%`** | **6.7× lighter than baseline (-85.2%)** |
| `spotlight.exe` (visible, 9 rows + real icons, `IRN`) | `5.9 MB` | — | Native Win32 GDI |
| `spotlight.exe` (visible, 9 rows + real icons, `PPR`) | `5.2 MB` | — | Native Win32 GDI |
| *Previous `v0.1.0` (`pkg/ui` D3D12 + `TIER_JUNK`)* | *`168.7 MB`* | — | — |
| *Baseline: Everything + Flow Launcher* | *`369.0 MB`* | — | — |

Index breakdown inside `indexer.exe` (48-bit MFT binary search, no `FrnMap` hash table):
- `names` buffer: `40.2 MB` (`24.2 B/entry`, single UTF-8 buffer, no lowercase copy)
- `entries` table: `19.9 MB` (`12.0 B/entry`: `parent_idx`, `name_off`, `name_len`, `flags`)
- `frns` array: `13.2 MB` (`8.0 B/entry`)
- **Total index:** **`74.3 MB`** (`44.2 B/entry`, `58.4 B/file`)

### Startup Time (Cold vs Warm Cache — `v0.1.0` benchmark)

| Phase | Cold (no cache) | Warm (verified cache) |
| --- | ---: | ---: |
| Pipe ready (`Status(ready=false)`) | `< 5 ms` | `< 5 ms` |
| Cache load + 64-bit checksum verify | `CACHE_MISS` | **`55 ms`** |
| USN journal delta replay | `0 ms` (`20` events) | **`0 ms`** (`0` events) |
| Cache save (`78.0 MB`, atomic replace) | `56–72 ms` | — |
| **Wall-clock to `READY`** | `8,216 ms` (`5,741 ms` warm MFT) | **`144 ms`** (**57× faster**) |
| Peak RAM during load (`PeakWS`) | `94.0 MB` | **`80.3 MB`** (streaming 1 MiB chunks) |

### `v0.2.0` Query Benchmarks (Incremental, Multi-Term, Filters, Typo Tolerance)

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

### Search Latency (Before vs After $O(T^2)$ Tail Fix)

| Query | Matches | Before (`server_search`) | **After (`server_search`)** | Pipe RTT | Speedup |
| --- | ---: | ---: | ---: | ---: | ---: |
| `explorer` | `774` | `58.2–111.7 ms` | **`6.80–8.28 ms`** | `17.9–22.5 ms` | **~10×** |
| `terminal` | `477` | `67.1–135.5 ms` | **`6.02–6.40 ms`** | `8.2–21.3 ms` | **~15×** |
| `chrome` | `915` | `65.6–76.1 ms` | **`6.74–7.07 ms`** | `22.1–22.7 ms` | **~10×** |
| `settings` | `3,735` | `87.0 ms` | **`8.60 ms`** | `16.7 ms` | **~10×** |
| `exe` | `13,942` | `85.9 ms` | **`8.28 ms`** | `20.4 ms` | **~10×** |
| `a` | `932,751` | `134.3 ms` | **`34.27–34.90 ms`** | `38.7 ms` | **~4×** |

### Live Stress Test (50,000 Files)

- Created & deleted **50,000 files** (50 subdirs × 1,000 files) while `indexer.exe` watched live USN events.
- Ingested `150,215` events, triggered 1 compaction in **`50 ms`** (`dead_bytes: 835,194 → 0`, `deleted: 50,064 → 0`).
- Diff against a fresh NTFS scan of `1,743,507` paths: **`only in live: 0`, `only in fresh: 0`, `stress remnants: 0`**.

---

## Architecture & Security

<p align="center">
  <img src="assets/architecture.svg" alt="Blood Spotlight split-privilege architecture" width="100%"/>
</p>

- **Read-only on NTFS:** `indexer.exe` opens `\\.\C:` with `GENERIC_READ` only — never modifies or deletes files.
- **Hardened named pipe (`\\.\pipe\BloodSpotlight.Index.v1`):**
  - Protected DACL restricted strictly to your user SID: `D:P(A;;GA;;;<USER_SID>)`.
  - `PIPE_REJECT_REMOTE_CLIENTS` + `FILE_FLAG_FIRST_PIPE_INSTANCE` (blocks squatting & remote clients).
  - Client verifies server PID is both **elevated** and running under the **same user SID** before sending queries.
- **Strict IPC allowlist:** Bounded binary protocol (`ipc/proto.blood`) accepts **only** `Status` (`1`) and `Search` (`2`). Maximum request `1,024 B`, query `256 B`, results `20`, response `64 KiB`. Unknown opcodes, bad magic/version, invalid UTF-8, oversized frames, and truncated reads never crash or hang the server.
- **Safe shell execution:** `Enter` (`ShellExecuteW`) and `Ctrl+Enter` (`ILCreateFromPathW` + `SHOpenFolderAndSelectItems`) execute exclusively inside the **non-elevated** UI process with raw UTF-16 paths — never builds command strings. Safe for spaces, `&`, `"`, `%`, and Unicode.
- **Privacy filter:** `show_other_users=false` by default filters other users' profile folders (e.g. `C:\Users\proof`, `C:\Users\CodexSandboxOffline`, `C:\Windows\ServiceProfiles`) **inside the indexer**, while keeping shared `C:\Users\Public` visible.
- **Tamper-resistant disk cache:** `C:\ProgramData\BloodSpotlight\index.bin` uses atomic `MoveFileExW` replacement and explicit-only ACLs (`SYSTEM` & `Administrators`: Full; `Users`: Read & Execute only). On startup, it validates magic (`BSIDX001`), version, drive, mode, **volume serial**, root FRN, user profile, **USN Journal ID**, USN cursor bounds (`first_usn ≤ saved_usn ≤ next_usn`), ascending 48-bit MFT order, entry bounds, and a **64-bit checksum**. Any mismatch (verified by flipping 1 byte) logs the exact reason and falls back to a full scan.
- **Single FFI boundary:** All Win32 bindings live inside `win32/` (`allow_ffi: true`); `index/` and `ipc/` are pure Blood with zero FFI and zero host capabilities.
- **Dev flag guard:** `--stop-file` is ignored unless `--dev` is explicitly passed.

---

## Install & Auto-Start (Windows Admin)

### One-Click Installer (Recommended for `v0.2.0+`)

Download `BloodSpotlight-Setup-<tag>-win-x64.exe` from [GitHub Releases](https://github.com/VesperAkshay/blood-spot/releases). The Inno Setup wizard explains permissions upfront, lets you choose your default theme (`Iron` or `Paper`) and logon auto-start, locks down explicit-only ACLs (`SYSTEM` & `Administrators`: Full; `Users`: RX) on `C:\Program Files\BloodSpotlight` and `C:\ProgramData\BloodSpotlight`, and registers both per-user `Priority=4` scheduled tasks.

*`winget` manifest templates are included in [`packaging/winget/`](packaging/winget/) for submission after publishing `v0.2.0`.*

### Portable Zip / PowerShell Installer

Installs to `C:\Program Files\BloodSpotlight\` (explicit ACL: `Users` Read & Execute only; `Admins/SYSTEM` Full), locks down `C:\ProgramData\BloodSpotlight`, and registers two `Priority=4` logon tasks strictly for your specified account:
- `BloodSpotlight-Indexer` (`RunLevel=Highest`, `Delay=0s`)
- `BloodSpotlight-UI` (`RunLevel=Limited`, `Delay=1s`, `--start-hidden`)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -TargetUser "$env:USERNAME" -Drive C
```

### Uninstall (Windows Admin)

Uninstall via **Settings → Apps → Blood Spotlight**, or run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Program Files\BloodSpotlight\uninstall.ps1"
```

Pass `-RemoveConfig` to also remove `%APPDATA%\BloodSpotlight\config.txt`.

> **Note:** Release binaries are currently unsigned (`v0.1.0` portable zip: `1.34 MB`). Windows SmartScreen may prompt on first run; verify downloads against `SHA256SUMS.txt` attached to each release.

---

## Controls

| Action | Shortcut |
| --- | --- |
| Toggle search bar | `Alt+Space` *(auto-fallback: `Win+Alt+Space` → `Ctrl+Shift+Space` → `Ctrl+Alt+K`)* |
| Select result | `Up` / `Down` |
| Open selected | `Enter` |
| Open row 1–9 directly | `Alt+1` … `Alt+9` |
| Reveal in Explorer | `Ctrl+Enter` |
| Hide bar | `Esc` or lose focus |
| Quit UI | `Ctrl+Q` |

---

## Configuration

Edit `%APPDATA%\BloodSpotlight\config.txt`:

```ini
# Preferred global hotkey chord (falls back automatically if already taken)
# hotkey=Alt+Space

# Theme: iron (dark default, IRN) or paper (light, PPR)
theme=iron

# Hide other users' profiles (e.g. C:\Users\proof) inside the elevated indexer.
# C:\Users\Public always stays visible.
show_other_users=false
```

### Built-in System Entries

Common Windows apps & settings that don't have straightforward filenames surface immediately with a `SYS` patina tag:
- **Apps:** `Terminal` (`wt.exe`), `Command Prompt` (`cmd.exe`), `PowerShell` (`powershell.exe`), `Task Manager`, `Control Panel`, `Calculator`, `Paint`
- **Settings (`ms-settings:*`):** `Settings`, `Display`, `Sound`, `Network`, `Bluetooth`, `Windows Update`, `Apps`

---

## Build from Source & Testing

Pinned toolchain (never auto-upgraded):
- **Blood:** `v0.0.28` ([`blood-0.0.28-windows-x86_64.zip`](https://github.com/anomalyco/blood/releases/tag/v0.0.28), SHA-256 `096ab95093b94792736121437f43f5eed7a240d14030196c126db79dd1f6aa0b`)
- **LLVM:** `23.1.7`
- **MSVC:** `14.39` + Windows SDK `10.0.22621`

```powershell
# Type-check all packages
foreach ($pkg in @("index","ipc","win32","indexer","spotlight")) { blood check $pkg }

# Run all 42 unit tests
blood test

# Build release binaries
blood build indexer --release -o dist\indexer.exe
blood build spotlight --release -o dist\spotlight.exe
blood build pipe_cli --release -o dist\pipe_cli.exe

# Diagnostics (from a normal non-elevated terminal)
.\dist\pipe_cli.exe status
.\dist\pipe_cli.exe search explorer
.\dist\pipe_cli.exe test-security
```

---

## Project Layout

```text
blood-spot/
├── index/          Pure Blood: contiguous names buffer, 48-bit MFT bsearch, SIMD search, USN journal, BSIDX001 cache
├── ipc/            Pure Blood: strict bounded binary IPC protocol (Status + Search allowlist)
├── win32/          Single allow_ffi package: NTFS ioctls, SID/DACL named pipe, ShellExecuteW, icons, streaming cache I/O
├── indexer/        Elevated daemon serving pipe immediately + loading/scanning/watching NTFS
├── spotlight/      Non-elevated native Win32 GDI floating bar (0 GPU DLLs), ferric.tech IRN/PPR theme, icons, built-ins
├── pipe_cli/       Diagnostic CLI (status, search, test-security)
├── packaging/      Inno Setup 6 installer script (installer.iss) and winget manifest templates
├── assets/         Animated ferric.tech SVGs and v0.1.0 screenshots
├── .github/        Windows CI (ci.yml) and tagged Release (release.yml) workflows
├── install.ps1     Elevated installer (explicit ACLs + Priority=4 per-user logon tasks)
└── uninstall.ps1   Clean uninstaller
```

---

## Known Limitations & Roadmap

- **Local NTFS drives only** (no ReFS/FAT/exFAT or network shares).
- **Single-volume indexing** (`C:` default; configurable via `-Drive`).
- **`Terminal` (`wt.exe`) icon** uses Windows' generic execution-alias stub icon because `WindowsApps\wt.exe` is a reparse point.
- **Planned for `v0.2.0`:** Real package icon extraction for `WindowsApps` aliases, multi-drive NTFS indexing, system tray menu & live theme switcher, and code signing.

---

## Changelog & License

- See [CHANGELOG.md](CHANGELOG.md) for the complete `v0.1.0` history.
- Released under the [MIT License](LICENSE).
