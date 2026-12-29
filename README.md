# blood_lab (`hlab`)

`blood_lab` (`hlab`) is the ground-up recreation of the Hero workstation tool (`lab`) in **Blood `0.0.26`**, including a single-binary CLI, a 4-domain `rpc_bin.sock` server (`--server`), and a native GPU window `hlab_ui` built with **PoraUI (`poraui.*`)**. Two programs: `hlab` (server and CLI, no window code) and `hlab_ui` (window only).

## Quick Install (One-Liner)

Bootstrap the Blood `0.0.26` toolchain, clone/update `blood_lab`, compile `hlab` into `~/hero/bin/hlab`, and install all known Blood Hero binaries:

```bash
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash
```

Install only `hlab`, or a specific subset of apps:

```bash
# Only Blood + hlab
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash -s -- --only-hlab

# Specific apps (supports --dry-run, --branch <name>, --pull, --continue-on-error)
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash -s -- --apps "hnav hoffice hbiz"
```

It can be run again at any time. At the end it takes away what is left of old names: programs such as `blood_whiteboard`, and their entries in hero_proc. An old program only goes when the new one is there and hero_proc uses it; data stays. `--no-clean` leaves them, `--restart` lets the services that run use the new programs, `--force` puts local work aside (in `git stash`, or on a branch) and takes the state of the Forge.

## Build & Install from a Local Checkout

```bash
make check          # libs, oschema gen-check, blood check, unit + PoraUI Harness tests
make install        # builds & installs ~/hero/bin/hlab and hlab_ui
```

## Command Surface

| Command | What it does |
| :--- | :--- |
| `hlab init [--dry-run]` | Verify `$HOME/hero` directories, check `hero_proc` & `hero_router`, and sync skills |
| `hlab path [--shell bash\|zsh\|sh\|json]` | Emit derived `$HOME/hero` shell exports |
| `hlab cd [QUERY]` | Best fuzzy local repo match under `$PATH_CODE` |
| `hlab secrets <status\|list\|get\|set\|delete\|exists\|unlock>` | Manage encrypted Hero secrets directly over `hero_router` `rpc.sock` |
| `hlab skills <sync\|check\|validate\|list\|get\|show\|find\|search-*>` | Multi-repo skills engine across `hero_skills` + `blood_skills` (Claude + AGY) |
| `hlab repo <list\|status\|path\|pull\|commit\|push\|branch\|clone\|user\|find\|info\|new\|delete>` | Local git workflow (safe protected-branch policy) + pure-Blood TLS 1.3 Forgejo REST client |
| `hlab build [NAME...\|all] [--list\|--check\|--release\|--no-install\|--restart\|--no-pull]` | Native Blood build orchestrator (resolves `hnav`, `hoffice`, `hbiz`, `hboard`, `hchat`, etc.) |
| `hlab apps <list\|names\|clean> [--dry-run]` | The Blood apps here: programs, state of the service, and what is left of old names. `clean` takes that away |
| `hlab repo push all -m MSG [--dry-run]` | Push every Blood repo that has something to push, `blood_lib` first. It stops at conflicts, secrets, or new commits on the Forge |
| `hlab service <list\|status\|start\|stop\|restart\|kill\|logs>` | Supervise Hero services over `hero_proc`; by the name of the program, such as `hboard` |
| `hlab proc <alive\|status\|list>` | Inspect `hero_proc` supervisor health and counts |
| `hlab keep <list\|set\|clear>` | Pin service commits in `$PATH_VAR/lab/keeps.toml` |
| `hlab tools infocheck [NAME\|.] [--json]` | Audit Hero / Blood repository contracts (`hero_repo.toml`, `workspace.blood`, `services/`) |
| `hlab agent [--claude\|--kimi\|--agy] [ARGS...]` | Thin launcher for AI coding CLIs |
| `hlab --server` / `--start` / `--status` / `--meta` | Standard Hero one-binary RPC daemon (`system`, `skills`, `repo`, `services` domains) |
| `hlab_ui` | Open the native PoraUI window (never starts the server) |

## Specification Ebook

The full audit of Rust `hero_lab` and architecture specification live in [docs/blood_lab_specs/](docs/blood_lab_specs/):

```bash
hdocs check docs/blood_lab_specs
hdocs build docs/blood_lab_specs
```
