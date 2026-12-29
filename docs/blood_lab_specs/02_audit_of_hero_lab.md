# Complete Audit of Rust `hero_lab`

Every command and library module in Rust `hero_lab` was audited by source footprint, daily utility, overlap with other Hero tools, and Blood-era relevance. The verdict splits the existing 34 top-level commands into four buckets: **Keep** (port cleanly), **Redo** (redesign for Blood + one-binary), **Simplify** (merge overlapping surfaces), and **Drop** (remove or leave in specialized services/flows).

## Footprint Overview

`hero_lab_lib` alone totals **~102,000 lines of Rust** across 24 module trees, plus 11 sibling crates (`hero_lab`, `hero_lab_server`, `hero_lab_types`, `hero_lab_agent`, `hero_cargo`, `hero_cargo_lib`, `herolib_forge`, `hero_forge_lib`, `hero_forge_report_lib`, `service_walker`, `lab_test`). Over 65% of that code sits in just six areas: `service`, `build`, `proc`, `oschema_intent`, `repo`, and `installers`.

```chart
type = "bar"
title = "Rust hero_lab_lib Footprint vs. Target blood_lab Scope (kLOC)"
x = ["service", "build", "proc", "oschema_intent", "repo", "installers", "users", "checker", "init", "agent", "skills"]

[[series]]
name = "Rust hero_lab_lib (actual kLOC)"
values = [21.5, 19.0, 8.3, 7.9, 6.6, 5.9, 5.4, 4.7, 4.4, 4.4, 3.8]

[[series]]
name = "Target blood_lab (projected kLOC)"
values = [3.0, 2.5, 1.5, 0.0, 3.0, 1.0, 0.0, 0.0, 1.2, 1.0, 1.8]
```

## Decision Map

```mindmap
# hero_lab Audit
- Keep (Port Cleanly)
  - repo (git + Forgejo)
  - cd & path
  - secrets (hero_router)
  - skills (hero_skills + blood_skills)
  - keep & registry
  - self (version, update, rollback)
- Redo (Blood-Native Redesign)
  - build (Blood-first + farm delegation)
  - tui -> BloodHeroUI (poraui.*)
  - blueprint (Blood + Rust oschema)
  - --server (blood_oschema + rpcbin)
- Simplify (Collapse Overlap)
  - service + services + proc + status + update -> service + proc
  - bf + builder + rust-builder -> farm
  - init (single idempotent bootstrap)
  - install (core dev tools only)
  - tools (infocheck, schemadoc, foundrycheck)
  - agent (thin launcher, drop separate kimi cmd)
- Drop (Out of Scope)
  - flow, do, test --hflow (owned by hero_cli / hero_reflex)
  - tools intent / oschema_intent (7.9k LOC -> skill/flow)
  - user (5.4k LOC -> ops flow)
  - check / checks.toml (4.7k LOC -> farm + Makefile)
  - forge (redundant with secrets + repo)
  - embedded gpg OpenPGP signer (use SSH signing)
  - hero_cargo, service_walker, forge_report crates
```

## Command-by-Command Audit Table

<!-- mdbooklet:avoid-break-start -->
| Rust Command | Current LOC | Verdict | Rationale & Target in `blood_lab` |
|---|---:|---|---|
| `lab repo` | 6,588 | **Keep** | Core daily workflow (`pull`, `push`, `commit`, `branch`, `new`, `delete`, `list`, `find`, `info`, `path`, fork+PR on read-only tokens). Drop legacy worktree sprawl unless explicitly needed. |
| `lab cd` | ~200 | **Keep** | Fast fuzzy repo path resolver for shell `cd` wrapper. |
| `lab path` | ~300 | **Keep** | Emits derived `$HOME/hero` shell exports (`bash`/`zsh`/`sh`/`json`). |
| `lab secrets` | 1,433 | **Keep** | Thin binary-RPC client to `hero_router`'s `secrets` domain (`get`, `set`, `list`, `delete`, `unlock`, `export`, `import`). |
| `lab skills` | 3,804 | **Keep** | Multi-repo skills sync (`hero_skills` + `blood_skills`), validation, `!!include:` expansion, Claude/Kimi/AGY rendering, symlink migration, search, and passive autosync. |
| `lab keep` | ~300 | **Keep** | Pin installed binaries at `build-<sha12>` in `$PATH_VAR/lab/keeps.toml`. |
| `lab registry` | 719 | **Keep** | Local cache of the farm's service registry (`status`, `refresh`, `find`, `show`). |
| `lab self` | 784 | **Keep** | `check`, `update`, `rollback` against farm `latest-<branch>`. Replace custom OpenPGP `gpg` signer with SSH commit signing (see Drop). |
| `lab build` | 18,985 | **Redo** | Redesign as **Blood-first** (`blood check/test/build`, `blood_lib` sync, `oschema gen`) + thin delegation to the build farm (`hero_build_orchestration`) or local `cargo`/`mbx` for Rust repos. Drops ~16k LOC of embedded Cargo/cross-compile machinery. |
| `lab tui` | ~2,500 | **Redo** | Replace `ratatui` TUI with optional native GPU **BloodHeroUI (`poraui.*`)** desktop window (`blood_lab --ui`), testable via `poraui.scene.Harness` and `--debug`. |
| `lab blueprint` | 238 | **Redo** | Scaffold one-binary **Blood** services from `.oschema` (using `blood_service` template + `blood_makefile` + `blood_lib`), with optional Rust mode. |
| `lab --server` | ~1,200 | **Redo** | One-binary Blood server using `blood_lib/command_line`, `blood_lib/rpcbin`, and `blood_oschema`-generated dispatch + embedded `META`. |
| `lab service` / `services` / `proc` / `status` / `update` | 30,358 | **Simplify** | Five overlapping commands collapse into **two**: `service` (lifecycle, `--download`, `update`, `core`, deployments, fleet `--all`) and `proc` (direct `hero_proc` daemon + job/run/log control). Eliminates legacy `<svc>_server` dual-naming once one-binary completes. |
| `lab bf` / `builder` / `rust-builder` | 3,716 | **Simplify** | Collapse three overlapping farm/builder namespaces into one **`farm`** command (`status`, `whoami`, `builders`, `builds`, `lock`, `promote`, `clean`). |
| `lab init` | 4,434 | **Simplify** | One clean, idempotent machine bootstrap: `hero_proc` → `hero_router` → core settings → `cfg/init.sh` → registry → `hero_skills` + `blood_skills`. Drop legacy `hero_cfg.toml` migration and redundant `setup`/`shell` sub-modes. |
| `lab install` | 5,889 | **Simplify** | Keep core developer toolchain installers (`blood`, `rust`, `base`, `mbx`, `dioxus`, `ai`, `hdocs`). Move niche desktop/container installers (`zed`, `yazi`, `aur`, `chrome`, `nerdctl`, `upx`, `onnxruntime`) out to flows or skills. |
| `lab tools` | 2,000 | **Simplify** | Keep `infocheck`, `schemadoc`, and `foundrycheck`. Drop one-off legacy validators (`deploycheck`, `identity`). |
| `lab agent` / `lab kimi` | 4,398 | **Simplify** | Merge into a single thin `agent` launcher (`claude`, `kimi`, `agy`, model slots, `--profile`, one-shot). Drop the standalone `lab kimi` top-level command and heavy Rust SDK embedding. |
| `lab flow` / `lab do` / `lab test` | 1,600 | **Drop** | Already owned by `hero` (`hero_cli`) and `hero_reflex`. Duplicating them in `lab` splits maintenance and confuses users. |
| `lab tools intent` | 7,885 | **Drop** | 7.9k LOC of OpenRouter prompt orchestration belongs in a `hero_reflex` flow or agent skill, not inside the core CLI binary. |
| `lab user` | 5,370 | **Drop** | Linux multi-user host provisioning (`useradd`, sudoers, systemd, SSH) belongs in an infrastructure ops flow (`vertical_deploy` / `hero_reflex`), not a developer workstation CLI. |
| `lab check` | 4,658 | **Drop** | `checks.toml` fleet sweep is superseded by build-farm test levels and per-repo `make test` / `blood test`. |
| `lab forge` | ~200 | **Drop** | Redundant with `lab secrets set FORGE_TOKEN` and `lab repo user`. |
| `lab gpg` | ~900 | **Drop** | Replace the custom OpenPGP (`pgp` crate) signer with standard Git SSH commit signing (`gpg.format = ssh`, supported natively by Forgejo). |
<!-- mdbooklet:avoid-break-end -->

## Key Simplification Wins

- **Command count:** 34 top-level commands → **12 crisp, non-overlapping commands** (`init`, `path`, `cd`, `repo`, `build`, `farm`, `service`, `proc`, `secrets`, `skills`, `install`, `tools`, plus `agent`, `self`, `blueprint`—or 14 depending on user sign-off in Chapter 7).
- **Code size:** Projected **~15,000–18,000 LOC** of clean Blood (an ~83% reduction vs. Rust `hero_lab_lib`), with zero hidden Cargo internals or duplicate RPC clients.
- **Compile & startup speed:** Blood incremental compilation with `blood_lib` builds in seconds rather than minutes of Rust workspace compilation.
