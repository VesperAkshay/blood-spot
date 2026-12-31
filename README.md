# Blood Spotlight

Lightweight native Windows 10/11 (x86-64) floating file search bar written in **Blood `0.0.28`** (pinned).
No Everything SDK, no WSL runtime, no Electron, no WebView.

## Architecture

- **`indexer.exe` (elevated, read-only):** scans NTFS volumes via `FSCTL_ENUM_USN_DATA` (`GENERIC_READ` only) and tracks live creates, renames, moves, and deletes via the USN Journal (`FSCTL_READ_USN_JOURNAL`). Stores filenames in one contiguous UTF-8 buffer with parent IDs (`~44.2 B/entry`, `~75 MB` for ~1.75M entries) and builds full paths lazily only for results.
- **`spotlight.exe` (normal non-elevated user):** borderless floating panel built with `pkg/ui`. Queries `indexer.exe` off the UI thread over a named pipe (`\\.\pipe\BloodSpotlight.Index.v1`) restricted strictly to your user SID (`D:P(A;;GA;;;<SID>)`, `PIPE_REJECT_REMOTE_CLIENTS`, `FILE_FLAG_FIRST_PIPE_INSTANCE`).
- **`pipe_cli.exe`:** diagnostic CLI for `status`, `search`, and `test-security`.
- All Win32 FFI lives in the single `win32` package.

## Measured Footprint (1.75M entries on `C:\`)

| Process | Idle `PrivateWS` (Task Manager) | Idle CPU |
| --- | --- | --- |
| `indexer.exe` | ~`75 MB` | `0.00%` |
| `spotlight.exe` | ~`87–88 MB` | `0.00%` |
| **Combined** | **~`162–163 MB`** | **`0.00%`** |

Typical search latency: `8–20 ms` for normal queries, `~30–42 ms` for single-character `"a"` (~936k hits). Live USN updates appear in **`186–465 ms`**.

## Install & Auto-Start (Admin required)

Installs to `C:\Program Files\BloodSpotlight\` (Admin/SYSTEM writable only; normal users Read & Execute only) and registers two logon tasks strictly for your main account (`2k22c` only):
- `BloodSpotlight-Indexer` (`RunLevel Highest`, elevated)
- `BloodSpotlight-UI` (`RunLevel Limited`, normal non-elevated user)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File F:\blood-spotlight\install.ps1
```

## Uninstall (Admin required)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Program Files\BloodSpotlight\uninstall.ps1"
```

Pass `-RemoveConfig` to also delete `%APPDATA%\BloodSpotlight\config.txt`.

## Controls

- **Toggle:** `Alt+Space` (falls back automatically to `Win+Alt+Space`, `Ctrl+Shift+Space`, or `Ctrl+Alt+K` if taken; footer shows the active chord).
- **Navigate:** `Up` / `Down`
- **Open:** `Enter` (runs via `ShellExecuteW` from the non-elevated UI; never builds a command string)
- **Reveal in Explorer:** `Ctrl+Enter` (`ILCreateFromPathW` + `SHOpenFolderAndSelectItems`)
- **Hide:** `Esc` or lose focus
- **Quit UI:** `Ctrl+Q`

## Configuration (`%APPDATA%\BloodSpotlight\config.txt`)

```ini
# hotkey=Alt+Space
show_other_users=false
```

- `hotkey=...` — preferred global hotkey chord (falls back if already taken).
- `show_other_users=false` (default) — filters out other users' profiles (e.g. `C:\Users\proof`, `C:\Users\CodexSandboxOffline`, `C:\Windows\ServiceProfiles`; shared `C:\Users\Public` stays visible) **inside the indexer**, because the elevated indexer can see names your non-elevated account cannot access. Set to `true` and restart `indexer.exe` to include them (still ranked below your account).

## Built-in Entries

Typing `settings`, `display`, `sound`, `network`, `bluetooth`, `update`, or `apps` surfaces Windows Settings (`ms-settings:*`) entries in the UI with an `S` badge.

## Build from Source

Requires Blood **`0.0.28`** (pinned — do not upgrade without testing):

```powershell
blood check
blood test
blood build indexer.main -o dist\indexer.exe
blood build spotlight.main -o dist\spotlight.exe
blood build pipe_cli.main -o dist\pipe_cli.exe
```

## Known Notes

- Local NTFS drives only; no file icons on Windows (`pkg/ui` limitation).
- The UI stays hidden via `set_visible(false)` (`~6.9 ms` show, zero leak) instead of closing/recreating the window (which saved `31.5 MB` but leaked `~6–8 MB` on reopen).
- `dev` flag `--stop-file` is disabled unless `--dev` is also passed.
