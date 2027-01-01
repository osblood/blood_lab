# Overview and Capabilities

Blood Lab (`hlab`) is the Hero workstation command-line tool, background RPC daemon, and visual control center written in Blood `0.0.29`. It gives developers and Hero operators one consistent interface to install deployments, supervise services, build and repair Blood applications, manage Git and Forgejo repositories, sync AI skills, and inspect encrypted secrets.

> **Part of Hero OS.** [Hero OS](https://bloodos.twin.tf/hero-os/) is all our apps together: one place to work for people and agents, on a machine that is yours. `hlab` is one of them. It installs all the others, and keeps them up to date.

## Two Apps, Three User Surfaces

Blood Lab separates execution from presentation so your workstation stays fast and resilient even while `hlab` itself is being updated:

<!-- mdbooklet:avoid-break-start -->
| Surface | Binary or Path | Purpose |
|---|---|---|
| **CLI and RPC Server** | `~/hero/bin/hlab` | Runs every workstation command directly in your terminal and exposes a 10-domain binary RPC daemon (`--server`) over `rpc_bin.sock`. Contains zero windowing code. |
| **Navigator App (`hnav`)** | `services/blood_lab/happs2/lab/` | Ten-tab interactive workstation console embedded in `hlab` and rendered inside Blood Navigator (`hnav`) or Hero Navigator (`happs/lab/`). |
| **Standalone GPU Window** | `~/hero/bin/hlab_ui` | Native desktop application built with PoraUI (`poraui.*`) that connects to the running `hlab` daemon over RPC without requiring a browser. |
<!-- mdbooklet:avoid-break-end -->

Both visual surfaces share the exact same ten tabs (**Services**, **Deployments**, **Build**, **Apps**, **Repos**, **Skills**, **Secrets**, **Tools**, **System**, and **Tasks**) and talk exclusively to a running `hlab --start` daemon. Neither screen starts the server implicitly.

<!-- mdbooklet:image width="100%" align="center" caption="Blood Lab running inside Blood Navigator (hnav) on the Services tab, showing live hproc service counts, status badges, and one-click lifecycle actions." -->
![Blood Lab Services tab in hnav](./img/01_services.png)

For users who prefer a dedicated desktop window outside Navigator, `hlab_ui` provides the same ten-tab workspace with a light/dark theme toggle and split-pane service log and pin inspection.

<!-- mdbooklet:image width="100%" align="center" caption="The standalone native PoraUI desktop window (hlab_ui) in light mode, connected live to hlab and hero_proc." -->
![Blood Lab standalone native PoraUI window](./img/08_hlab_ui.png)

## Core Capabilities

Blood Lab consolidates every routine Hero workstation operation into ten cohesive areas:

<!-- mdbooklet:avoid-break-start -->
| Area | What You Can Do |
|---|---|
| **Services** | Inspect every `hero_proc`-supervised service, filter by running/stopped/failed, start/stop/restart/kill services, tail logs, and pin versions with `keeps.toml`. |
| **Deployments** | Verify workstation readiness across layered sets (`minimal`, `core`, `workstation`, `developer`), install missing apps, download prebuilt binaries, update installed stacks, or reset cleanly. |
| **Build** | Compile local Blood repositories on this machine (`target/`), run `make check` or `make test`, install into `~/hero/bin`, restart services, and optionally run bounded AI-assisted build repair (`--repair` / `--fix`). |
| **Apps** | Track all 19 canonical Blood applications (`h*` binaries), view installed vs. missing apps, and remove legacy binary names or stale `hero_proc` registrations safely. |
| **Repos** | Scan local checkouts in `$PATH_CODE`, inspect dirty states and branches, fast-forward pull, commit (with automatic message generation), push in dependency order (`poraui` and `blood_lib` first), and search or manage Forgejo repositories. |
| **Skills** | Validate, search, read, and sync AI skill packs from `hero_skills` and `blood_skills` into local Claude and Antigravity directories. |
| **Secrets** | Check `hero_router` secret store status, search metadata without leaking values, pipe new values safely via `stdin`, delete keys, and request browser unlock codes. |
| **Tools** | Run `infocheck` repository manifest audits against `hero_repo.toml` and service layout rules. |
| **System** | Bootstrap canonical Hero directories (`hlab init`), generate shell `PATH_*` exports (`hlab path`), jump to checkouts (`hlab cd`), and launch AI coding agents (`claude`, `kimi`, `agy`). |
| **Tasks** | Monitor long-running builds, installs, downloads, clones, resets, and pushes executed as detached `hero_proc` jobs that survive closing the UI or upgrading `hlab`. |
<!-- mdbooklet:avoid-break-end -->

## Coexistence with Rust `lab`

Blood Lab uses the same command vocabulary as the Rust `lab` CLI for all Blood repositories and can take its place at `~/.local/bin/lab` while keeping the Rust binary beside it as `lab_rust`. Any command that only the Rust tool supports—such as building or pushing a Rust repository, `lab builder`, `lab user`, `lab bf`, `lab release`, or `lab repo merge`—is transparently handed off to `lab_rust` with the original arguments.

To switch `~/.local/bin/lab` to `hlab` (and switch back at any time):

```bash
# Put hlab in place of lab while keeping Rust lab as lab_rust
mv ~/.local/bin/lab ~/.local/bin/lab_rust
ln -s ~/hero/bin/hlab ~/.local/bin/lab

# Restore Rust lab if needed
mv -f ~/.local/bin/lab_rust ~/.local/bin/lab
```

### Intentional Safety Differences from `lab`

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
