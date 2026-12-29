# Open Questions and Decisions Needed

Before writing the first line of Blood code in `blood_lab`, please confirm the following six design decisions. Each option lists our recommended default.

## 1. Blood 0.0.26 Status (Decided)

**Decision:** `blood_lib`, `blood_oschema`, and `blood_skills` are now upgraded to **Blood `0.0.26`**, so `blood_lab` builds cleanly on `0.0.26` from day one. PoraUI (`poraui.*`) compatibility with `0.0.26` will be verified when implementing the `--ui` package.

## 2. Scope of `blood_lab build` for Rust Repositories

**Context:** Nearly 19,000 LOC of Rust `hero_lab` is Cargo/mbx/cross-platform build orchestration.

- **Option A (Recommended):** `blood_lab build` handles **Blood repos natively** (`blood check/test/build`, `blood_lib` sync, `oschema gen`) and handles **Rust repos thinly** (delegate clean checkouts to `hero_build_orchestration` over `rpc_bin.sock`, or invoke `cargo` + `mbx` locally for dirty checkouts—no embedded Cargo metadata/dependency graph solver).
- **Option B:** Make `blood_lab build` Blood-only and leave Rust builds to the farm or legacy `lab`.

## 3. Git Implementation Strategy (`pkg/git` vs. `git` Subprocess)

**Context:** Rust `hero_lab` embeds `libgit2` (`hero_system_sal_lib_git`) and avoids spawning `git`. Blood `0.0.26` ships `pkg/git`, which handles local repo reads well, while HTTPS Forge auth, Git LFS, and merge/conflict workflows are simplest via system `git`.

- **Option A (Recommended):** Use Blood `pkg/git` for fast local reads (`HEAD`, branch, status, diff, rev-parse) and clean, explicit `std.sys.Process` calls to `git` for remote fetch/push/clone/LFS/merge (with `FORGE_TOKEN` / `FORGE_KEY` auth injected cleanly per call).
- **Option B:** Implement everything in pure Blood (`pkg/git` + `pkg/http` smart-HTTP git protocol) with zero `git` binary dependency.

## 4. Dropped Commands Confirmation

Please confirm you agree with dropping the following from `blood_lab` (leaving them in their dedicated owners or as `hero_reflex` flows):

| Dropped Command | Current Rust LOC | Proposed Owner |
|---|---:|---|
| `lab flow`, `lab do`, `lab test --hflow` | 1,600 | `hero` (`hero_cli`) + `hero_reflex` |
| `lab tools intent` (`oschema_intent`) | 7,885 | Agent skill / `hero_reflex` flow |
| `lab user` (Linux host user provisioning) | 5,370 | Ops flow (`vertical_deploy` / `hero_reflex`) |
| `lab check` (`checks.toml` fleet sweep) | 4,658 | Build farm test levels + `make test` |
| `lab gpg` (custom OpenPGP signer) | 900 | Standard Git SSH commit signing (`gpg.format = ssh`) |
| `lab kimi`, `lab forge` | ~600 | Merged into `agent` and `secrets` / `repo` |

Let us know if any of these **must** remain inside `blood_lab`.

## 5. Native UI (`blood_lab --ui`) Timing and Scope

**Context:** BloodHeroUI / PoraUI (`poraui.*`) gives us a native GPU window replacing `ratatui`.

- **Option A (Recommended):** Ship `--ui` as an optional sub-feature built in **M3** (Services, Repos, Skills, Secrets panes), while keeping the CLI binary lean and headless-friendly (no GUI libraries required on headless Linux servers unless `--ui` is built/enabled).
- **Option B:** Build `--ui` in **M1** as a primary deliverable alongside the CLI.
- **Option C:** Split the desktop UI into a separate `blood_lab_ui` binary so server boxes never pull in GPU/window dependencies.

## 6. Binary Name at Cutover

- **Option A (Recommended):** Develop and install as `blood_lab` during M0–M3; when M4 parity is reached, install as `lab` (with `blood_lab` symlinked for transition).
- **Option B:** Keep the permanent command name `blood_lab` (or `blab`) alongside Rust `lab`.
