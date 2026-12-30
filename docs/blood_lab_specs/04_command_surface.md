# Proposed CLI and RPC Command Surface

`blood_lab` cuts Rust `hero_lab`'s 34 top-level commands down to a clean, predictable surface of **14 top-level commands** (plus standard one-binary daemon/UI flags). Every read/list/check command supports `--json`, and every command follows consistent exit codes (`0` = ok, `1` = error/failed check, `2` = usage error, `3` = stopped/absent for `--status`).

> What is there today, and where it differs from `lab` on purpose: *Command Surface* in the README, and `hlab COMMAND --help`. This page is the plan.

## Top-Level Commands

| Command | Summary | Replaces in Rust `hero_lab` |
|---|---|---|
| `init` | Idempotent machine bootstrap (`hero_proc`, `hero_router`, settings, `init.sh`, registry, skills). | `init` (simplified) |
| `path` | Emit derived `$HOME/hero` shell exports (`--shell bash\|zsh\|sh\|json`). | `path` |
| `cd` | Print best-matching local repo path for the shell `cd` wrapper. | `cd` |
| `repo` | Forgejo + Git workflow (`pull`, `push`, `commit`, `branch`, `new`, `delete`, `list`, `find`, `info`, `path`, `user`). | `repo`, `forge` |
| `build` | Blood-first build (`check`, `test`, `build`, `install`, `--restart`) + farm/local delegation for Rust repos. | `build` (redone) |
| `farm` | Build farm control (`status`, `whoami`, `builders`, `builds`, `logs`, `lock`, `promote`, `release`, `clean`). | `bf`, `builder`, `rust-builder`, `release` |
| `service` | Manage one service, tag, deployment, or `--all` (`--start`, `--stop`, `--restart`, `--status`, `--download`, `update`, `logs`, `core`). | `service`, `services`, `status`, `update` |
| `proc` | Direct `hero_proc` supervisor control (`alive`, `start`, `stop`, `status`, `jobs`, `runs`, `logs`). | `proc` |
| `registry` | Query/refresh the box's cached service registry (`status`, `refresh`, `find`, `show`). | `registry` |
| `keep` | Hold installed binaries at a pinned commit (`set`, `list`, `clear`). | `keep` |
| `secrets` | Encrypted Hero secrets/settings via `hero_router` (`get`, `set`, `list`, `delete`, `unlock`, `export`, `import`). | `secrets` |
| `skills` | Multi-repo skills sync & query across `hero_skills` + `blood_skills` (`sync`, `check`, `validate`, `list`, `get`, `find`, `show`, `search-*`, `tag-set`, `edit`). | `skills` (enhanced) |
| `install` | Install core developer toolchains (`blood`, `rust`, `base`, `mbx`, `dioxus`, `ai`, `hdocs`). | `install` (trimmed) |
| `tools` | Repo & contract hygiene (`infocheck`, `schemadoc`, `foundrycheck`, `blueprint`). | `tools`, `blueprint` |
| `agent` | Thin launcher & one-shot runner for Claude / Kimi / AGY (`--claude`, `--kimi`, `--agy`, `--model`, `--profile`). | `agent`, `kimi` |
| `self` | Binary provenance & updates (`check`, `update`, `rollback`). | `self` (simplified) |

## Standard One-Binary Flags

Provided uniformly by `blood_lib/command_line`:

```bash
blood_lab --server              # run RPC server in foreground on rpc_bin.sock
blood_lab --start               # register and start under hero_proc
blood_lab --stop                # stop gracefully on SIGTERM
blood_lab --restart             # stop + start
blood_lab --status              # check liveness (exit 3 if stopped)
blood_lab --health              # RPC health check
blood_lab --logs [--follow]     # tail hero_proc logs
blood_lab --meta                # print embedded service metadata
blood_lab --version             # print branch + commit (empty if dirty)
blood_lab --ui [--debug NAME]   # open native BloodHeroUI desktop console
```

## Binary RPC Domains (`--server`)

Exposed on `$PATH_SOCKETS/local/blood_lab/rpc_bin.sock` and defined in `services/blood_lab/oschemas/` so `hero_reflex`, `hero_code`, and `hero_desktop` can call `blood_lab` cleanly without shelling out:

| Domain | Core Methods |
|---|---|
| `system` | `health`, `info`, `paths`, `quality_get`, `quality_set` |
| `settings` | `get`, `set`, `list`, `delete` (proxied to `hero_router`) |
| `repo` | `list`, `find`, `info`, `path`, `pull`, `push`, `commit`, `create` |
| `skills` | `list`, `get`, `validate`, `sync`, `tag_set` |
| `services` | `list`, `status`, `start`, `stop`, `restart`, `update`, `keep_list`, `keep_set` |
| `build` | `build`, `farm_status`, `registry_refresh` |
