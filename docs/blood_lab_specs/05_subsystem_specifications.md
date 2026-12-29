# Core Subsystem Specifications

This chapter defines the behaviour, contracts, and edge cases of each major subsystem in `blood_lab`.

## Paths, Configuration, and Secrets

- **Derived paths:** Every path derives from `$HOME/hero` (`PATH_ROOT`). Subtrees are `$PATH_ROOT/code`, `$PATH_ROOT/build`, `$PATH_ROOT/var`, `$PATH_ROOT/var/sockets`, `$PATH_ROOT/bin`, and `$PATH_ROOT/cfg`.
- **Binary location:** `blood_lab` installs at `~/.local/bin/blood_lab` (or `~/.local/bin/lab` once cut over), never inside `$PATH_ROOT/bin`.
- **Secrets via `hero_router`:** `packages/secrets` connects to `$PATH_SOCKETS/local/hero_router/rpc_bin.sock` using `lib/rpcbin`. No secret is written to plaintext files; `FORGE_KEY` is the sole in-memory process override.
- **Core settings:** `FORGE_TOKEN`, `FORGE_URL`, `HERO_QUALITY_LEVEL` (`development | integration | main`), `HERO_BUILD_FARM`, `LAB_FARM`.

## Git and Forge (`repo`, `cd`)

- **Name resolution:** Exact basename, `org/repo`, full HTTPS/SSH URL, or unique substring match. Ambiguous substrings fail loudly with candidate names (only `cd` ranks matches).
- **Safe push rules:**
  - Direct pushes to `integration` or `main` on multi-branch repos require `--hotfix` (or `--force`).
  - Dirty dependencies are never auto-committed.
  - Read-only tokens automatically fork to `<login>/<repo>`, push the branch, and open or reuse a PR against upstream.
  - Under `FORGE_KEY`, SSH remotes and foreign hosts are refused before committing.
- **Commit signing:** Replace Rust `hero_lab`'s custom OpenPGP `lab gpg` engine with standard SSH commit signing (`gpg.format = ssh`), enrolling the machine's public key on Forgejo via REST API.

## Multi-Repo Skills Sync (`skills`)

`blood_lab skills` treats multi-repo skills as a first-class concept from day one (matching the enhancement just landed in Rust `hero_lab`):

- **Canonical sources:**
  1. `$PATH_CODE/hero_skills/skills` (`lhumina_code/hero_skills`, primary, required).
  2. `$PATH_CODE/blood_skills/skills` (`blood_code/blood_skills`, synced alongside; best-effort clone if missing, falling back to default branch when the machine's quality branch is absent).
- **Validation:** Unified loader walks all active roots into one registry, catching:
  - Bad `snake_case` names, missing `.md`/`.toml` sidecars, stray files outside `references/`/`scripts/`/`examples/`/`resources/`.
  - Duplicate skill names **across repos**.
  - Invalid `tags` or `technology` values (including `blood`).
  - Broken `/skill:<name>` references, metadata `links`, `./` relative links, cross-dir `../` links, and `!!include:` cycles or asset collisions.
- **Installation targets:**
  - `~/.claude/skills/<name>/SKILL.md` (+ assets, plus combined `hero_mother/SKILL.md`).
  - `~/.gemini/config/skills/<kebab-name>/SKILL.md` (with `/skill:` references rewritten to kebab-case + assets).
  - Legacy symlinks (e.g. from standalone `scripts/skills.py`) are cleanly unlinked and replaced with real managed directories.
  - `~/.agents/skills` → `~/.claude/skills`, `~/.agents/AGENTS.md` → `~/.claude/CLAUDE.md` (preserving everything below `<!-- personal:begin -->`), and `~/.kimi-code/agents/default/`.
- **Passive autosync:** Combined commit stamp (`<hero_head>+blood_skills=<blood_head>`) in `~/.claude/skills/.lab-stamp`, rate-limited fast-forward-only fetch (15 min TTL), skipped when any skills repo is dirty or mid-merge.

## Build and Farm (`build`, `farm`)

Instead of embedding 19k LOC of Cargo/cross-compile orchestration, `blood_lab build` splits cleanly by language:

| Repo Type | Detection | Execution Path |
|---|---|---|
| **Blood repo** | `workspace.blood` or `package.blood` | Native Blood flow: verify Blood toolchain (`0.0.26`), sync `blood_lib` into `lib/`, run `oschema gen` if `services/*/oschemas/` exists, run `blood pkg lock`, `blood check`, `blood lint`, `blood test`, `blood build`, install binary to `$PATH_ROOT/bin`, optional `--restart`. |
| **Rust repo (clean checkout + farm on)** | `Cargo.toml` | Delegate to `hero_build_orchestration` over `rpc_bin.sock`, print live build link, wait, download & atomically install artifacts. |
| **Rust repo (dirty or `--no-farm`)** | `Cargo.toml` | Invoke `cargo` directly with `CARGO_TARGET_DIR=$PATH_BUILD/target/<platform>` and `mbx` wrapper (no embedded `hero_cargo_lib`). |

`blood_lab farm` speaks directly to `hero_build_orchestration` over `rpc_bin.sock` for `status`, `whoami`, `builders`, `builds`, `logs`, `lock sync`, `promote`, and `release` (dependency-ordered channel promotion).

## Services, Registry, and Proc (`service`, `proc`, `registry`, `keep`)

- **One binary per service:** Every service is addressed by its bare name (`hero_indexer`, `blood_foundry`, `blood_planner`) with `--server` as its daemon flag. No `<svc>_server` dual-naming.
- **`hero_proc` client:** Direct binary RPC client (`lib/rpcbin`) to `$PATH_SOCKETS/local/hero_proc/rpc_bin.sock` for service start/stop/restart/status/logs and job/run inspection.
- **Registry & Keep:** Cache the build farm's service registry locally; honour `$PATH_VAR/lab/keeps.toml` (`build-<sha12>`) so pinned services are never overwritten by `update` or `--download`.

## Optional Native Desktop UI (`--ui`, BloodHeroUI / PoraUI)

`blood_lab --ui` replaces Rust `hero_lab`'s terminal `ratatui` TUI with a native GPU desktop console built with **BloodHeroUI / PoraUI (`poraui.*`)** (see `/skill:blood_hero_ui`):

- **Four focused views** (left rail / `poraui.tabs`):
  1. **Services:** Live status table (`poraui.table` + `poraui.Collection`), Start / Stop / Restart / Update buttons, live log drawer (`poraui.drawer`).
  2. **Repos & Build:** Local checkouts, dirty/ahead/behind badges (`poraui.badge`), quick Pull / Push / Build actions, build farm status chart (`poraui.bar_chart`).
  3. **Skills:** Searchable list across `hero_skills` + `blood_skills`, validation status badge, one-click Sync button.
  4. **Settings & Secrets:** Masked secret editor (`poraui.input` + `poraui.modal`), read-only derived paths table.
- **Built-in testability:**
  - Hostless unit tests for every workflow via `poraui.scene.Harness` (`redraw`, `speak`, `click`, model assertions).
  - Live window automation via `lib/ui_debug` (`blood_lab --ui --debug`) so agents can verify layout and workflows end-to-end.
