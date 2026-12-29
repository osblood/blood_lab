# Vision, Principles, and Blood 0.0.26 Target

`blood_lab` recreates the Hero workstation tool (`lab`) from first principles in **Blood 0.0.26**, replacing ~102,000 lines of accumulated Rust across 12 crates and 34 top-level commands with a lean, fast, single-binary Blood CLI, binary RPC server, and optional native GPU BloodHeroUI (`poraui.*`) desktop console.

## Why Recreate `lab` in Blood

Rust `hero_lab` grew organically over two years as every Hero subsystem (Cargo orchestration, remote rust-builders, build farm, Forgejo git, libgit2, OpenPGP signing, ratatui TUI, Linux user provisioning, AI agent launchers, oschema intent drafters, hflow runners, installers) landed in one workspace. The result is:

- **Massive footprint:** 12 workspace crates, >102k lines of Rust in `hero_lab_lib` alone (`service` 21.5k, `build` 19.0k, `proc` 8.3k, `oschema_intent` 7.9k, `repo` 6.6k, `installers` 5.9k, `users` 5.4k, `checker` 4.7k, `init` 4.4k, `agent` 4.4k, `skills` 3.8k).
- **Overlapping commands:** Three overlapping build-farm/builder surfaces (`bf`, `builder`, `rust-builder`), four overlapping service/status/update surfaces (`service`, `services`, `proc`, `status`, `update`), and duplicated flow/intent commands that already belong to `hero` (`hero_cli`) and `hero_reflex`.
- **Rust-centric assumptions:** Nearly 20k lines exist solely to manage Cargo workspaces, `Cargo.lock` pins, `mbx`, and cross-compiling Rust crates—while the Hero platform itself is rapidly moving services and native apps to Blood.

Recreating `lab` in Blood is **not** a line-by-line translation. It is a deliberate simplification that keeps the daily 20% of commands that deliver 95% of workstation value, delegates heavy orchestration to existing Hero services (`hero_proc`, `hero_router`, `hero_build_orchestration`, `hero_reflex`), and makes Blood a first-class citizen alongside Rust.

## Core Design Principles

1. **One binary, three faces:** `blood_lab` follows the Hero one-binary model (`blood_one_binary`):
   - `blood_lab <cmd>` — fast, scriptable CLI (`--json` on every read/inspect command).
   - `blood_lab --server` — binary RPC server on `$PATH_SOCKETS/local/blood_lab/rpc_bin.sock` with embedded `META` and standard lifecycle flags (`--start`, `--stop`, `--restart`, `--status`, `--logs`, `--health`, `--meta`).
   - `blood_lab --ui` — optional native GPU desktop console built with **BloodHeroUI / PoraUI (`poraui.*`)**, testable headlessly with `poraui.scene.Harness` and live with `--debug` (`blood_ui_debug`).
2. **One axiom for paths:** Every path derives deterministically from `$HOME/hero` (`PATH_ROOT`, `PATH_CODE`, `PATH_BUILD`, `PATH_VAR`, `PATH_SOCKETS`). Never read path overrides from environment variables.
3. **Secrets stay in `hero_router`:** `FORGE_TOKEN`, `FORGE_URL`, `HERO_QUALITY_LEVEL`, and API keys are read/written over `hero_router`'s binary socket (`rpc_bin.sock`), never from ad-hoc config files. The sole in-memory override remains `FORGE_KEY`.
4. **Delegate, never duplicate:** Flows live in `hero_reflex` / `hero_cli`. Process supervision lives in `hero_proc`. Heavy cross-platform compilation and release builds live in `hero_build_orchestration`. `blood_lab` is a thin, reliable client of those services over `rpc_bin.sock`.
5. **Pure core, explicit effects:** Business logic lives in pure Blood packages declaring `needs { ... }` capabilities (`std.sys.Fs`, `std.sys.Net`, `std.sys.Process`) so unit tests run deterministically with `provide { std.sys.MemFs }` and mock RPC transports without touching the host machine.

## Target Toolchain: Blood 0.0.26

`blood_lab` targets **Blood `0.0.26`** (the newest release, published December 28, 2026).

| Capability | Blood 0.0.26 Support | Impact on `blood_lab` |
|---|---|---|
| Standard packages | `pkg/git`, `pkg/toml`, `pkg/json`, `pkg/http`, `pkg/tls` (`tls.Tls`), `pkg/crypto` (`crypto.Crypto`), `pkg/sql`, `pkg/tar`, `pkg/zstd` | Eliminates dozens of external Rust crates; single coherent standard library. |
| Effects & testing | `needs` / `fails` / `provide { std.sys.MemFs }` | Fast, hermetic tests for skills sync, path resolution, manifest checks, and config generation. |
| Native UI | `ui`, `ui.app`, **BloodHeroUI / PoraUI (`poraui.*`)** | Native GPU dashboard replacing `ratatui`, with hostless `poraui.scene.Harness` tests. |
| Breaking changes in 0.0.26 | `{ CONST }` struct pattern always binds (use `{ CONST: CONST }`); `bytes.Writer` dropped (use `Vec<u8>`); `std.Storable` required on generic `http`/`sql`/`ui.View` fns; `blood daemon` removed; `RawWalk.next_raw()`. | Starting fresh on `0.0.26` avoids carrying any `0.0.25` migration debt. |

> **Toolchain status:** `blood_lib`, `blood_oschema`, and `blood_skills` have been upgraded to Blood `0.0.26` (along with `hero_lab`'s `lab install blood`). PoraUI `v0.2.0` upstream currently lists `0.0.25` and should be verified on `0.0.26` before building the `--ui` package.
