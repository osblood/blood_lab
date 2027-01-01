# Architecture

Blood Lab follows the Hero one-binary architecture in Blood `0.0.29`: a single headless binary (`hlab`) embeds its OSchema contracts and Navigator happs while serving ten binary RPC domains over a Unix domain socket, and a separate GPU binary (`hlab_ui`) renders the standalone native desktop window.

## Component and Package Structure

The repository is organized into reusable Blood library packages (`packages/*`), the CLI and RPC server (`server/`), the thin executable entry point (`bin/`), the standalone PoraUI desktop window (`ui/`), and the carried service contract and Navigator apps (`services/blood_lab/`).

```mindmap
# Blood Lab
- Binaries
  - hlab (CLI + 10-domain RPC daemon)
  - hlab_ui (standalone PoraUI window)
- Navigator Apps
  - services/blood_lab/happs2/lab (hnav)
  - services/blood_lab/happs/lab (Hero Navigator copy)
- Core Packages
  - lab_core (paths, args, unix_rpc)
  - lab_build (apps, deployments, download, repair)
  - lab_repo (git_ops, forge REST, commit messages)
  - lab_services (hero_proc, keeps, tasks, infocheck)
  - lab_skills (hero_skills + blood_skills sync)
  - lab_secrets (hero_router secrets client)
- External Daemons
  - hero_proc (service supervisor + background tasks)
  - hero_router (local RPC sessions + encrypted secrets)
  - Forgejo & Build Master (remote repos + prebuilt bins)
```

### Why `hlab` and `hlab_ui` Are Two Binaries

Keeping windowing and GPU libraries out of `hlab` ensures the CLI and background daemon start instantaneously, compile without graphics toolkits on headless Linux servers, and stay lightweight when invoked from shell scripts or `hero_proc`. Meanwhile, `hlab_ui` links PoraUI (`poraui.*`) and talks to `hlab` exclusively through the same `rpc_bin.sock` contract used by `hnav`.

<!-- mdbooklet:avoid-break-start -->
| Surface | Binary or Path | Purpose |
|---|---|---|
| **CLI and RPC Server** | `~/hero/bin/hlab` | Runs every workstation command directly in your terminal and exposes a 10-domain binary RPC daemon (`--server`) over `rpc_bin.sock`. Contains zero windowing code. |
| **Navigator App (`hnav`)** | `services/blood_lab/happs2/lab/` | Ten-tab interactive workstation console embedded in `hlab` and rendered inside Blood Navigator (`hnav`) or Hero Navigator (`happs/lab/`). |
| **Standalone GPU Window** | `~/hero/bin/hlab_ui` | Native desktop application built with PoraUI (`poraui.*`) that connects to the running `hlab` daemon over RPC without requiring a browser. |
<!-- mdbooklet:avoid-break-end -->

Both windows have the same ten tabs: **Services**, **Deployments**, **Build**, **Apps**, **Repos**, **Skills**, **Secrets**, **Tools**, **System** and **Tasks**. They talk only to a running `hlab --start`. Neither of them starts it.

## Ten-Domain Binary RPC Surface

When started with `hlab --server` (or managed via `hlab --start`), Blood Lab binds `$PATH_SOCKETS/local/blood_lab/rpc_bin.sock`, authenticates local clients through `hero_router` sessions, and dispatches **64 typed RPC methods across 10 OSchema domains**. All read-only methods carry `@readonly` annotations so Hero Navigator can query them safely without mutating state.

```chart
type   = "bar"
title  = "Blood Lab RPC Methods per OSchema Domain (64 Total)"
x      = ["repo", "services", "secrets", "deployments", "skills", "system", "tasks", "build", "apps", "tools"]
width  = 900
height = 420

[[series]]
name = "RPC Methods"
data = [17, 12, 7, 6, 6, 5, 5, 3, 2, 1]
```

Every domain is defined as source-of-truth `.oschema` files under `services/blood_lab/oschemas/<domain>/`, compiled at build time by `hoschema` into `server/gen/*_api.blood`, and embedded directly inside `hlab` so `hlab --meta` and Navigator can inspect the live contract without needing a local repository checkout. See the **OSchema Contracts** chapter at the end of this manual for generated SVG diagrams of all ten domains.

## Layered Deployment Model

Deployments compose cumulatively: each tier inherits all members of the tier below it and installs them in dependency order so foundational services (`hrouter`, `hreflex`, `hfoundry`) are healthy before higher-level apps start.

<!-- mdbooklet:avoid-break-start -->
| Deployment | Extends | Added Members | Cumulative Total |
|---|---|---|---|
| `minimal` | — | `hrouter` | 1 |
| `core` | `minimal` | `hreflex`, `hfoundry`, `hcode`, `hdocs`, `hoffice`, `hagent`, `hnav` | 8 |
| `workstation` *(default)* | `core` | `hcommunicator`, `hplanner`, `hbiz`, `hboard`, `hpub` | 13 |
| `developer` (`all`) | `workstation` | `hoschema`, `hbuildmaster`, `ui_tools`, `skills`, `hproc`, `hsal`, `hindex`, `hembed`, `hproxy`, `hbuilder` | 23 |
<!-- mdbooklet:avoid-break-end -->

```chart
type   = "bar"
title  = "Cumulative Members per Layered Deployment"
x      = ["minimal", "core", "workstation", "developer"]
width  = 860
height = 380

[[series]]
name = "Total Members"
data = [1, 8, 13, 23]
```

Standby Blood services (`hproc`, `hsal`, `hindex`, `hembed`, `hproxy`, `hbuilder`) in the `developer` tier are installed beside their active platform counterparts without being started automatically unless you explicitly request them.

## Background Tasks and Self-Update Resilience

Long-running workstation actions—such as `hlab build`, `hlab install`, `hlab update`, `hlab service --download`, `hlab reset`, `hlab repo push --all`, and `hlab repo clone`—are never executed inline inside a UI event loop. Instead, the `tasks` domain submits them as detached jobs under `hero_proc`:

1. The UI calls a `*_start` RPC method (for example `build.build_start` or `deployments.install_start`), which registers a tracked job and returns its `task_id` immediately.
2. `hero_proc` runs the `hlab` CLI command in the background and streams stdout/stderr to a task log.
3. The UI polls `tasks.task_list` and `tasks.task_log` every few seconds while any task is running.
4. Even if `hlab update` replaces the `hlab` binary and restarts the daemon mid-run, the `hero_proc` job finishes cleanly and the UI automatically opens a fresh RPC session on its next poll.

## Transparent Handover to Rust `lab_rust`

When `~/.local/bin/lab` is symlinked to `~/hero/bin/hlab` and the Rust binary is preserved at `~/.local/bin/lab_rust`, `server/hand_over.blood` inspects each invocation before executing:

- **Rust-only top-level commands** (`bf`, `blueprint`, `builder`, `check`, `do`, `flow`, `forge`, `kimi`, `registry`, `release`, `rust-builder`, `status`, `test`, `tui`, `user`) are forwarded via `exec_replace` directly to `lab_rust`.
- **Rust-only subcommands** (such as `repo merge`, `repo worktree`, `secrets share/export/import/rotate`, `proc start/stop/clean`, `tools deploycheck`, and `install rust/base/ai`) are forwarded transparently.
- **Rust repository builds and pushes** (`hlab build <rust_repo>`, `hlab repo push <rust_repo>`, or build flags like `--farm` and `--locked`) detect `Cargo.toml` repositories and delegate to `lab_rust` automatically.
- **Self-protection:** `lab self` is intentionally never delegated to `lab_rust`, preventing the Rust binary from overwriting the `hlab` symlink; update `hlab` using `hlab update hlab`.

### Take the place of the Rust lab

`hlab` has the same words as the Rust `lab`, for all Blood repositories.

To switch `~/.local/bin/lab` to `hlab` (and switch back at any time):

```bash
# Put hlab in place of lab while keeping Rust lab as lab_rust
mv ~/.local/bin/lab ~/.local/bin/lab_rust
ln -s ~/hero/bin/hlab ~/.local/bin/lab

# Restore Rust lab if needed
mv -f ~/.local/bin/lab_rust ~/.local/bin/lab
```

### What `hlab` does differently, on purpose

Several subcommands intentionally adopt stricter, non-destructive defaults in `hlab`:

<!-- mdbooklet:avoid-break-start -->
| Operation | Behavior in `hlab` | Behavior in Rust `lab` | Why It Changed |
|---|---|---|---|
| `build --check` | Runs types, lint, and tests (`make check`) without building | Performs a dry run | Use `--dry-run` for dry runs; `--check` validates code. |
| `service NAME` | Shows current status only | Installs and starts the service | Read-only inspection should never mutate state. |
| `service NAME status` | Exits `0` if running, `3` if stopped | Exits `0` regardless | Allows reliable shell scripting and health checks. |
| `repo pull` | Fast-forward only (`--ff-only`) | Auto-commits local work and merges | Local work is never committed or rewritten unasked. |
| `repo branch NAME` | Carries uncommitted changes cleanly | Commits and pushes first | Keeps branch switching local and predictable. |
| `repo list` | Lists local checkouts in `$PATH_CODE` | Queries the remote Forge | Use `hlab repo find` to query Forgejo remotely. |
| `repo new ORG/NAME` | Creates a **private** repository by default | Creates public unless `-p` is passed | Prevents accidental publication; pass `--public` explicitly. |
| `repo visibility` | Requires `--public --yes` to publish | Not available | Published Git history cannot be recalled once seen. |
| `secrets set FORGE_TOKEN` | Refused with guidance to use `lab` | Also updates Git login and email | Keeps identity side effects in one place. |
| `agent` | Launches `claude` by default | Launches `kimi` for one prompt | Pass `--kimi` or `--agy` to pick another agent. |
<!-- mdbooklet:avoid-break-end -->

<!-- mdbooklet:page-break -->
